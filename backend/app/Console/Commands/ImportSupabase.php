<?php

namespace App\Console\Commands;

use App\Enums\RemovalReason;
use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Takes over the data of the Supabase version of Organizer.
 *
 * Reads the document `scripts/export-supabase.sql` writes. Ids of
 * households and things stay the same, so printed labels keep working and
 * the import can be checked against the old data. People keep their
 * password: the hashes are taken over as they are.
 */
class ImportSupabase extends Command
{
    protected $signature = 'organizer:import {file=- : The export document; "-" reads it from standard input}
        {--photos= : A folder holding the photos at their storage paths}';

    protected $description = 'Import households, things and accounts from the Supabase version';

    /** @var array<string, int> old user id => new user id */
    private array $users = [];

    public function handle(): int
    {
        $source = $this->argument('file') === '-' ? 'php://stdin' : $this->argument('file');
        $data = json_decode((string) file_get_contents($source), true);
        if (! is_array($data) || ! isset($data['households'], $data['users'])) {
            $this->error('This is not an export of the Supabase version.');

            return self::FAILURE;
        }

        $known = DB::table('households')->whereIn('id', array_column($data['households'], 'id'))->pluck('name');
        if ($known->isNotEmpty()) {
            $this->error('Already imported: '.$known->implode(', ').'. Nothing was changed.');

            return self::FAILURE;
        }

        $skippedPhotos = DB::transaction(fn () => $this->import($data));

        $this->info(sprintf(
            'Imported %d households, %d cabinets, %d boxes, %d items and %d accounts.',
            count($data['households']), count($data['cabinets']), count($data['boxes']), count($data['items']), count($data['users']),
        ));
        if ($skippedPhotos > 0) {
            $this->warn("{$skippedPhotos} photos were not found and left out. Pass --photos=<folder> to take them over.");
        }

        return self::SUCCESS;
    }

    /**
     * @param  array<string, list<array<string, mixed>>>  $data
     * @return int the number of photos whose file was missing
     */
    private function import(array $data): int
    {
        foreach ($data['users'] as $row) {
            $existing = User::firstWhere('email', $row['email']);
            // Inserted past the model, which would hash the hash again.
            $this->users[$row['id']] = $existing?->id ?? DB::table('users')->insertGetId([
                'email' => $row['email'],
                'name' => $row['name'] ?: Str::before($row['email'], '@'),
                // The same algorithm under the name PHP gives it.
                'password' => preg_replace('/^\$2a\$/', '\$2y\$', (string) $row['encrypted_password']),
                'email_verified_at' => now(),
                'created_at' => $row['created_at'],
                'updated_at' => now(),
            ]);
        }

        // Things had a number per kind; now a household counts all of them
        // together. Existing numbers stay, so labels stay valid.
        $highest = [];
        $number = function (string $household, mixed $value) use (&$highest): ?int {
            $number = ctype_digit((string) $value) && (int) $value > 0 ? (int) $value : null;
            $highest[$household] = max($highest[$household] ?? 0, $number ?? 0);

            return $number;
        };
        $numbered = [];
        foreach (['cabinets' => 'container_number', 'boxes' => 'container_number', 'items' => 'item_number'] as $table => $column) {
            foreach ($data[$table] as $row) {
                $numbered[$table][$row['id']] = $number($row['household_id'], $row[$column]);
            }
        }
        // A number entered by hand that is no number gets the next free one.
        foreach ($numbered as $table => $numbers) {
            foreach ($data[$table] as $row) {
                $numbered[$table][$row['id']] ??= ++$highest[$row['household_id']];
            }
        }

        foreach ($data['households'] as $row) {
            DB::table('households')->insert([
                'id' => $row['id'], 'name' => $row['name'], 'last_number' => $highest[$row['id']] ?? 0,
                'created_at' => $row['created_at'], 'updated_at' => $row['updated_at'],
            ]);
        }
        $owners = array_column($data['households'], 'created_by', 'id');
        foreach ($data['members'] as $row) {
            if (! isset($this->users[$row['user_id']])) {
                continue;
            }
            DB::table('household_user')->insert([
                'household_id' => $row['household_id'],
                'user_id' => $this->users[$row['user_id']],
                'role' => ($owners[$row['household_id']] ?? null) === $row['user_id'] ? 'owner' : ($row['role'] === 'admin' ? 'admin' : 'member'),
                'joined_at' => $row['joined_at'],
            ]);
        }
        // A household whose creator is gone still needs somebody who may delete it.
        foreach ($data['households'] as $row) {
            $members = DB::table('household_user')->where('household_id', $row['id']);
            if ((clone $members)->where('role', 'owner')->doesntExist()) {
                $first = (clone $members)->orderByRaw("role = 'admin' desc")->orderBy('joined_at')->value('user_id');
                (clone $members)->where('user_id', $first)->update(['role' => 'owner']);
            }
        }
        foreach ($data['invitations'] as $row) {
            DB::table('invitations')->insert([
                'id' => $row['id'], 'household_id' => $row['household_id'], 'email' => $row['email'],
                'invited_by' => $this->users[$row['invited_by']] ?? null, 'status' => $row['status'],
                'created_at' => $row['created_at'], 'updated_at' => $row['created_at'],
            ]);
        }

        foreach (['categories', 'tags'] as $table) {
            foreach ($data[$table] as $row) {
                DB::table($table)->insert([...$row, 'updated_at' => $row['created_at']]);
            }
        }
        foreach ($data['cabinets'] as $row) {
            DB::table('cabinets')->insert([
                'id' => $row['id'], 'household_id' => $row['household_id'], 'number' => $numbered['cabinets'][$row['id']],
                'title' => $row['title'], 'description' => $row['description'] ?? '', 'location' => $row['location'] ?? '',
                'created_at' => $row['created_at'], 'updated_at' => $row['updated_at'],
            ]);
        }
        // Boxes first without a place: a box may sit in one that comes later.
        foreach ($data['boxes'] as $row) {
            DB::table('boxes')->insert([
                'id' => $row['id'], 'household_id' => $row['household_id'], 'number' => $numbered['boxes'][$row['id']],
                'title' => $row['title'], 'description' => $row['description'] ?? '',
                'created_at' => $row['created_at'], 'updated_at' => $row['updated_at'],
            ]);
        }
        foreach ($data['boxes'] as $row) {
            DB::table('boxes')->where('id', $row['id'])->update([
                'cabinet_id' => $row['parent_box_id'] === null ? $row['cabinet_id'] : null,
                'parent_box_id' => $row['parent_box_id'],
            ]);
        }
        foreach ($data['items'] as $row) {
            DB::table('items')->insert([
                'id' => $row['id'], 'household_id' => $row['household_id'], 'number' => $numbered['items'][$row['id']],
                'title' => $row['title'],
                'description' => trim(($row['description'] ?? '')."\n".($row['notes'] ?? '')),
                'external_barcode' => $row['external_barcode'] ?? '',
                'created_at' => $row['created_at'], 'updated_at' => $row['updated_at'],
            ]);
        }
        foreach ($data['item_locations'] as $row) {
            DB::table('item_locations')->insert([
                'id' => $row['id'], 'item_id' => $row['item_id'], 'quantity' => max(0, (int) $row['quantity']),
                'cabinet_id' => $row['box_id'] === null ? $row['cabinet_id'] : null, 'box_id' => $row['box_id'],
                'created_at' => $row['created_at'], 'updated_at' => $row['updated_at'],
            ]);
        }

        DB::table('cabinet_category')->insert($data['cabinet_categories']);
        DB::table('box_category')->insert($data['box_categories']);
        DB::table('category_item')->insert($data['item_categories']);
        DB::table('item_tag')->insert($data['item_tags']);

        foreach ($data['removals'] as $row) {
            $permanent = $row['removal_type'] === 'permanent';
            // The old version kept reason and note in one text: "gifted:Anna".
            [$key, $note] = array_pad(explode(':', (string) $row['reason'], 2), 2, '');
            $reason = $permanent ? RemovalReason::tryFrom($key) : null;
            DB::table('removals')->insert([
                'id' => $row['id'], 'item_id' => $row['item_id'], 'user_id' => $this->users[$row['removed_by']] ?? null,
                'quantity' => $row['quantity_removed'], 'permanent' => $permanent,
                'reason' => $permanent ? ($reason ?? RemovalReason::Consumed)->value : null,
                'note' => trim($reason !== null ? $note : (string) $row['reason']),
                'cabinet_id' => $row['box_id'] === null ? $row['cabinet_id'] : null, 'box_id' => $row['box_id'],
                'removed_at' => $row['removed_at'],
            ]);
        }
        foreach ($data['returns'] as $row) {
            DB::table('removal_returns')->insert([
                'removal_id' => $row['removal_id'], 'user_id' => $this->users[$row['returned_by']] ?? null,
                'quantity' => $row['quantity_returned'], 'returned_at' => $row['returned_at'],
            ]);
        }
        foreach ($data['box_removals'] as $row) {
            DB::table('box_removals')->insert([
                'id' => $row['id'], 'box_id' => $row['box_id'], 'user_id' => $this->users[$row['removed_by']] ?? null,
                'note' => trim((string) $row['reason']), 'removed_at' => $row['removed_at'], 'returned_at' => $row['returned_at'],
            ]);
        }

        foreach ($data['field_definitions'] as $row) {
            DB::table('field_definitions')->insert([...$row, 'unit' => $row['unit'] ?? '', 'updated_at' => $row['created_at']]);
        }
        foreach ($data['field_values'] as $row) {
            DB::table('item_field_values')->insert([
                'item_id' => $row['item_id'], 'field_definition_id' => $row['field_id'],
                'value_text' => $row['value_text'], 'value_number' => $row['value_number'],
                'value_date' => $row['value_date'], 'value_bool' => $row['value_bool'],
                'created_at' => $row['updated_at'], 'updated_at' => $row['updated_at'],
            ]);
        }
        foreach ($data['category_fields'] as $row) {
            DB::table('category_field_definition')->insert([
                'category_id' => $row['category_id'], 'field_definition_id' => $row['field_id'],
            ]);
        }

        $households = array_column($data['items'], 'household_id', 'id');
        $skipped = 0;
        foreach ($data['item_photos'] as $row) {
            $file = rtrim((string) $this->option('photos'), '/').'/'.$row['storage_path'];
            if ($this->option('photos') === null || ! is_file($file)) {
                $skipped++;

                continue;
            }
            $path = "photos/{$households[$row['item_id']]}/{$row['item_id']}/".basename($row['storage_path']);
            Storage::put($path, (string) file_get_contents($file));
            DB::table('item_photos')->insert([
                'id' => $row['id'], 'item_id' => $row['item_id'], 'path' => $path,
                'created_at' => $row['created_at'], 'updated_at' => $row['created_at'],
            ]);
        }

        return $skipped;
    }
}
