<?php

namespace Tests\Feature;

use App\Models\Household;
use App\Models\Item;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ImportSupabaseTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_takes_over_a_household_with_accounts_things_and_history(): void
    {
        [$file, $ids] = $this->export();

        $this->artisan('organizer:import', ['file' => $file])
            ->expectsOutputToContain('Imported 1 households, 1 cabinets, 2 boxes, 2 items and 2 accounts.')
            ->assertSuccessful();

        // People sign in with the password they had.
        $this->postJson('/api/v1/auth/login', ['email' => 'lars@example.com', 'password' => 'old-password', 'device_name' => 'iPhone'])
            ->assertOk();

        $household = Household::findOrFail($ids['household']);
        $lars = User::firstWhere('email', 'lars@example.com');
        $this->assertSame('owner', $household->roleOf($lars));
        $this->assertSame('member', $household->roleOf(User::firstWhere('email', 'anna@example.com')));

        // Numbers stay; the box whose number was no number got the next free one.
        $this->assertSame(7, $household->last_number);
        Sanctum::actingAs($lars);
        $base = "/api/v1/households/{$household->id}";
        $this->getJson("{$base}/cabinets")->assertJsonPath('data.0.number', 1)->assertJsonPath('data.0.categories', ['Werkzeug']);
        $this->getJson("{$base}/boxes?number=7")->assertJsonPath('data.0.title', 'Dose')->assertJsonPath('data.0.parent_box_id', $ids['box']);
        $this->getJson("{$base}/boxes?number=2")->assertJsonPath('data.0.cabinet_id', $ids['cabinet']);

        $this->getJson("/api/v1/items/{$ids['item']}")
            ->assertJsonPath('data.number', 6)
            ->assertJsonPath('data.quantity', 5)
            ->assertJsonPath('data.box_id', $ids['box'])
            ->assertJsonPath('data.description', "klein\nM4");
        $this->getJson("/api/v1/items/{$ids['item']}/removals")->assertJsonCount(1, 'data')->assertJsonPath('data.0.quantity_out', 1);
        $history = $this->getJson("/api/v1/items/{$ids['item']}/history")->json('data');
        $this->assertSame(['gone', 'returned', 'taken_out'], array_column($history, 'kind'));
        $this->assertSame(['gifted', 'Anna'], [$history[0]['reason'], $history[0]['note']]);
        $this->getJson("/api/v1/items/{$ids['item']}/fields")->assertJsonPath('values.0.number', 250)->assertJsonPath('values.0.field.unit', 'ml');

        // The next thing continues the count.
        $this->assertSame(8, $this->create($household, 'items', ['title' => 'Neu'])['number']);

        // A second run changes nothing.
        $this->artisan('organizer:import', ['file' => $file])->expectsOutputToContain('Already imported')->assertFailed();
        $this->assertSame(3, Item::count());
    }

    public function test_it_refuses_a_file_that_is_no_export(): void
    {
        $file = tempnam(sys_get_temp_dir(), 'export');
        file_put_contents($file, '{"hello": "world"}');

        $this->artisan('organizer:import', ['file' => $file])->assertFailed();
    }

    /**
     * @return array{string, array<string, string>}
     */
    private function export(): array
    {
        $id = fn () => (string) Str::uuid();
        $ids = ['household' => $id(), 'lars' => $id(), 'anna' => $id(), 'cabinet' => $id(), 'box' => $id(), 'tin' => $id(),
            'item' => $id(), 'other' => $id(), 'category' => $id(), 'field' => $id(), 'out' => $id(), 'gone' => $id()];
        $at = '2026-10-01T10:00:00+00:00';
        $stamps = ['created_at' => $at, 'updated_at' => $at];
        // The old backend wrote bcrypt hashes under the name "$2a$".
        $hash = preg_replace('/^\$2y\$/', '\$2a\$', password_hash('old-password', PASSWORD_BCRYPT, ['cost' => 4]));

        $data = [
            'users' => [
                ['id' => $ids['lars'], 'email' => 'lars@example.com', 'encrypted_password' => $hash, 'name' => null, 'created_at' => $at],
                ['id' => $ids['anna'], 'email' => 'anna@example.com', 'encrypted_password' => $hash, 'name' => 'Anna', 'created_at' => $at],
            ],
            'households' => [['id' => $ids['household'], 'name' => 'Zuhause', 'created_by' => $ids['lars'], ...$stamps]],
            'members' => [
                ['household_id' => $ids['household'], 'user_id' => $ids['lars'], 'role' => 'admin', 'joined_at' => $at],
                ['household_id' => $ids['household'], 'user_id' => $ids['anna'], 'role' => 'member', 'joined_at' => $at],
            ],
            'invitations' => [],
            'categories' => [['id' => $ids['category'], 'household_id' => $ids['household'], 'name' => 'Werkzeug', 'created_at' => $at]],
            'tags' => [],
            'cabinets' => [['id' => $ids['cabinet'], 'household_id' => $ids['household'], 'container_number' => '1', 'title' => 'Regal', 'description' => null, 'location' => 'Keller', ...$stamps]],
            'boxes' => [
                ['id' => $ids['tin'], 'household_id' => $ids['household'], 'container_number' => 'A-7', 'title' => 'Dose', 'description' => '', 'cabinet_id' => null, 'parent_box_id' => $ids['box'], ...$stamps],
                ['id' => $ids['box'], 'household_id' => $ids['household'], 'container_number' => '2', 'title' => 'Kiste', 'description' => '', 'cabinet_id' => $ids['cabinet'], 'parent_box_id' => null, ...$stamps],
            ],
            'items' => [
                ['id' => $ids['item'], 'household_id' => $ids['household'], 'item_number' => 6, 'title' => 'Schrauben', 'description' => 'klein', 'notes' => 'M4', 'external_barcode' => null, ...$stamps],
                ['id' => $ids['other'], 'household_id' => $ids['household'], 'item_number' => 1, 'title' => 'Hammer', 'description' => '', 'notes' => '', 'external_barcode' => '', ...$stamps],
            ],
            'item_locations' => [
                ['id' => $id(), 'item_id' => $ids['item'], 'quantity' => 5, 'cabinet_id' => null, 'box_id' => $ids['box'], ...$stamps],
                ['id' => $id(), 'item_id' => $ids['other'], 'quantity' => 1, 'cabinet_id' => $ids['cabinet'], 'box_id' => null, ...$stamps],
            ],
            'cabinet_categories' => [['cabinet_id' => $ids['cabinet'], 'category_id' => $ids['category']]],
            'box_categories' => [],
            'item_categories' => [['item_id' => $ids['other'], 'category_id' => $ids['category']]],
            'item_tags' => [],
            'item_photos' => [],
            'removals' => [
                ['id' => $ids['out'], 'item_id' => $ids['item'], 'removal_type' => 'temporary', 'quantity_removed' => 3, 'reason' => 'Werkstatt', 'removed_by' => $ids['lars'], 'removed_at' => '2026-10-02T10:00:00+00:00', 'cabinet_id' => null, 'box_id' => $ids['box']],
                ['id' => $ids['gone'], 'item_id' => $ids['item'], 'removal_type' => 'permanent', 'quantity_removed' => 2, 'reason' => 'gifted:Anna', 'removed_by' => $ids['lars'], 'removed_at' => '2026-10-04T10:00:00+00:00', 'cabinet_id' => null, 'box_id' => $ids['box']],
            ],
            'returns' => [['removal_id' => $ids['out'], 'quantity_returned' => 2, 'returned_by' => $ids['anna'], 'returned_at' => '2026-10-03T10:00:00+00:00']],
            'box_removals' => [['id' => $id(), 'box_id' => $ids['box'], 'reason' => '', 'removed_by' => $ids['lars'], 'removed_at' => $at, 'returned_at' => $at]],
            'field_definitions' => [['id' => $ids['field'], 'household_id' => $ids['household'], 'name' => 'Volumen', 'kind' => 'number', 'unit' => 'ml', 'role' => null, 'created_at' => $at]],
            'field_values' => [['item_id' => $ids['item'], 'field_id' => $ids['field'], 'value_text' => null, 'value_number' => 250, 'value_date' => null, 'value_bool' => null, 'updated_at' => $at]],
            'category_fields' => [['category_id' => $ids['category'], 'field_id' => $ids['field']]],
        ];

        $file = tempnam(sys_get_temp_dir(), 'export');
        file_put_contents($file, json_encode($data));

        return [$file, $ids];
    }
}
