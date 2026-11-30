<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * What a device needs to work without a connection and to send its changes later.
 */
class OfflineApiTest extends TestCase
{
    use RefreshDatabase;

    private const TINY_JPEG = '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=';

    public function test_the_snapshot_holds_the_whole_household(): void
    {
        $household = $this->signInWithHousehold();
        $this->householdOf(auth()->user(), 'Keller')->cabinets()->create(['number' => 1, 'title' => 'Fremdes Regal']);
        $base = "/api/v1/households/{$household->id}";

        $this->create($household, 'categories', ['name' => 'Vorrat']);
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste', 'cabinet_id' => $cabinet['id']]);
        $item = $this->create($household, 'items', ['title' => 'Mehl', 'box_id' => $box['id'], 'quantity' => 4, 'categories' => ['Vorrat']]);
        $this->postJson("/api/v1/items/{$item['id']}/move", ['quantity' => 1, 'from' => ['box_id' => $box['id']], 'to' => ['cabinet_id' => $cabinet['id']]])->assertOk();
        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['quantity' => 2, 'box_id' => $box['id']])->assertOk();
        $this->postJson("/api/v1/boxes/{$box['id']}/take-out")->assertNoContent();
        $this->putJson("/api/v1/items/{$item['id']}/best-before", ['date' => '2027-03-14', 'field_name' => 'Haltbar bis'])->assertNoContent();
        $field = $this->getJson("{$base}/fields")->json('data.0');
        $this->postJson("/api/v1/fields/{$field['id']}/categories", ['categories' => ['Vorrat']])->assertNoContent();

        $snapshot = $this->getJson("{$base}/snapshot")->assertOk();

        $snapshot
            ->assertJsonPath('household.id', $household->id)
            ->assertJsonPath('household.role', 'owner')
            ->assertJsonCount(1, 'cabinets')
            ->assertJsonPath('cabinets.0.title', 'Regal')
            ->assertJsonPath('boxes.0.cabinet_id', $cabinet['id'])
            ->assertJsonPath('items.0.quantity', 4)
            ->assertJsonPath('items.0.categories', ['Vorrat'])
            ->assertJsonCount(2, 'locations')
            // The first place of an item is the one it was put in first.
            ->assertJsonPath('locations.0.box_id', $box['id'])
            ->assertJsonPath('locations.0.quantity', 3)
            ->assertJsonPath('locations.1.cabinet_id', $cabinet['id'])
            ->assertJsonPath('removals.0.quantity_out', 2)
            ->assertJsonPath('removals.0.from_box_id', $box['id'])
            ->assertJsonPath('box_removals.0.box_id', $box['id'])
            ->assertJsonCount(1, 'categories')
            ->assertJsonPath('fields.0.role', 'expiry')
            ->assertJsonPath('values.0.item_id', $item['id'])
            ->assertJsonPath('values.0.field_id', $field['id'])
            ->assertJsonPath('values.0.date', '2027-03-14')
            ->assertJsonPath('category_fields.0.category', 'Vorrat')
            ->assertJsonPath('category_fields.0.field_id', $field['id'])
            ->assertJsonCount(0, 'photos');
    }

    public function test_a_stranger_gets_no_snapshot_and_no_numbers(): void
    {
        $household = $this->signInWithHousehold();
        Sanctum::actingAs(User::factory()->create());

        $this->getJson("/api/v1/households/{$household->id}/snapshot")->assertNotFound();
        $this->postJson("/api/v1/households/{$household->id}/numbers", ['count' => 5])->assertNotFound();
    }

    public function test_reserved_numbers_are_skipped_by_everyone_else(): void
    {
        $household = $this->signInWithHousehold();
        $base = "/api/v1/households/{$household->id}";
        $first = $this->create($household, 'cabinets', ['title' => 'Regal']);

        $this->postJson("{$base}/numbers", ['count' => 3])
            ->assertCreated()
            ->assertExactJson(['data' => ['first' => 2, 'last' => 4]]);
        $this->postJson("{$base}/numbers", ['count' => 0])->assertUnprocessable();
        $this->postJson("{$base}/numbers", ['count' => 201])->assertUnprocessable();

        $next = $this->create($household, 'boxes', ['title' => 'Kiste']);
        $this->assertSame([1, 5], [$first['number'], $next['number']]);
    }

    public function test_a_device_creates_things_under_ids_and_numbers_it_chose(): void
    {
        $household = $this->signInWithHousehold();
        $base = "/api/v1/households/{$household->id}";
        $this->postJson("{$base}/numbers", ['count' => 10])->assertCreated();
        [$cabinetId, $boxId, $itemId] = [(string) Str::uuid(), (string) Str::uuid(), (string) Str::uuid()];

        $cabinet = $this->create($household, 'cabinets', ['id' => $cabinetId, 'number' => 7, 'title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['id' => $boxId, 'number' => 3, 'title' => 'Kiste', 'cabinet_id' => $cabinetId]);
        $item = $this->create($household, 'items', ['id' => $itemId, 'number' => 10, 'title' => 'Mehl', 'box_id' => $boxId]);

        $this->assertSame([$cabinetId, 7], [$cabinet['id'], $cabinet['number']]);
        $this->assertSame([$boxId, 3, $cabinetId], [$box['id'], $box['number'], $box['cabinet_id']]);
        $this->assertSame([$itemId, 10, $boxId], [$item['id'], $item['number'], $item['box_id']]);
        $this->getJson("/api/v1/items/{$itemId}")->assertOk()->assertJsonPath('data.number', 10);

        // A number is used once, whatever kind of thing took it.
        $this->postJson("{$base}/boxes", ['number' => 10, 'title' => 'Zweite Kiste'])->assertUnprocessable()->assertJsonValidationErrors('number');
        // An id as well.
        $this->postJson("{$base}/items", ['id' => $itemId, 'number' => 4, 'title' => 'Zucker'])->assertUnprocessable()->assertJsonValidationErrors('id');
        // Numbers nobody reserved are not for choosing.
        $this->postJson("{$base}/items", ['number' => 11, 'title' => 'Zucker'])->assertUnprocessable()->assertJsonValidationErrors('number');
        $this->postJson("{$base}/items", ['number' => 99, 'title' => 'Zucker'])->assertUnprocessable()->assertJsonValidationErrors('number');

        // The counter went past the reserved block when it was reserved.
        $this->assertSame(11, $this->create($household, 'items', ['title' => 'Salz'])['number']);
    }

    public function test_numbers_belong_to_the_person_who_reserved_them(): void
    {
        $household = $this->signInWithHousehold();
        $this->postJson("/api/v1/households/{$household->id}/numbers", ['count' => 5])->assertCreated();

        $partner = User::factory()->create();
        $household->users()->attach($partner, ['role' => 'member']);
        Sanctum::actingAs($partner);

        $this->postJson("/api/v1/households/{$household->id}/items", ['number' => 2, 'title' => 'Mehl'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('number');
        $this->postJson("/api/v1/households/{$household->id}/numbers", ['count' => 2])
            ->assertCreated()
            ->assertExactJson(['data' => ['first' => 6, 'last' => 7]]);
        $this->assertSame(6, $this->create($household, 'items', ['number' => 6, 'title' => 'Mehl'])['number']);
    }

    public function test_a_change_sent_twice_happens_once(): void
    {
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Schrauben', 'quantity' => 5]);
        $key = ['Idempotency-Key' => (string) Str::uuid()];

        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 2], $key)->assertOk()->assertJsonPath('data.quantity', 7);
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 2], $key)
            ->assertNoContent()
            ->assertHeader('Idempotent-Replay', 'true');
        $this->getJson("/api/v1/items/{$item['id']}")->assertJsonPath('data.quantity', 7);

        // Another key is another change; so is no key at all.
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1], ['Idempotency-Key' => (string) Str::uuid()])->assertOk();
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1])->assertOk()->assertJsonPath('data.quantity', 9);
    }

    public function test_a_refused_change_can_be_sent_again_under_its_key(): void
    {
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Schrauben', 'quantity' => 1]);
        $key = ['Idempotency-Key' => 'take-two'];

        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['quantity' => 2, 'reason' => 'consumed'], $key)->assertUnprocessable();
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1])->assertOk();
        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['quantity' => 2, 'reason' => 'consumed'], $key)
            ->assertOk()
            ->assertJsonPath('data.quantity', 0);
        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['quantity' => 2, 'reason' => 'consumed'], $key)->assertNoContent();
    }

    public function test_keys_of_one_person_do_not_block_another(): void
    {
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Schrauben', 'quantity' => 5]);
        $key = ['Idempotency-Key' => 'same-for-both'];
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1], $key)->assertOk();

        $partner = User::factory()->create();
        $household->users()->attach($partner, ['role' => 'member']);
        Sanctum::actingAs($partner);

        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1], $key)->assertOk()->assertJsonPath('data.quantity', 7);
        $this->postJson("/api/v1/items/{$item['id']}/stock", ['delta' => 1], ['Idempotency-Key' => str_repeat('x', 65)])->assertUnprocessable();
    }

    public function test_pieces_taken_out_offline_are_put_back_by_the_id_the_device_chose(): void
    {
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Schrauben', 'quantity' => 5]);
        $removal = (string) Str::uuid();

        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['id' => $removal, 'quantity' => 3, 'cabinet_id' => null, 'box_id' => null])->assertOk();
        $this->getJson("/api/v1/items/{$item['id']}/removals")->assertJsonPath('data.0.id', $removal);
        $this->postJson("/api/v1/items/{$item['id']}/put-back", ['quantity' => 2, 'removal_ids' => [$removal]])->assertOk();
        $this->getJson("/api/v1/items/{$item['id']}/removals")->assertJsonPath('data.0.quantity_out', 1);
    }

    public function test_names_properties_and_photos_take_the_id_of_the_device(): void
    {
        Storage::fake();
        $household = $this->signInWithHousehold();
        $base = "/api/v1/households/{$household->id}";
        $item = $this->create($household, 'items', ['title' => 'Mehl']);
        [$category, $tag, $field, $expiry, $photo] = array_map(fn () => (string) Str::uuid(), range(1, 5));

        $this->assertSame($category, $this->create($household, 'categories', ['id' => $category, 'name' => 'Vorrat'])['id']);
        $this->assertSame($tag, $this->create($household, 'tags', ['id' => $tag, 'name' => 'bio'])['id']);
        $this->assertSame($field, $this->create($household, 'fields', ['id' => $field, 'name' => 'Gewicht', 'kind' => 'number', 'unit' => 'g'])['id']);
        // A name the household already has keeps its property, whatever id the device suggests.
        $this->postJson("{$base}/fields", ['id' => (string) Str::uuid(), 'name' => 'gewicht', 'kind' => 'number'])->assertOk()->assertJsonPath('data.id', $field);

        $this->putJson("/api/v1/items/{$item['id']}/best-before", ['date' => '2027-03-14', 'field_name' => 'Haltbar bis', 'field_id' => $expiry])->assertNoContent();
        $this->putJson("/api/v1/items/{$item['id']}/fields/{$expiry}", ['value' => '2027-04-01'])->assertOk()->assertJsonPath('data.date', '2027-04-01');

        $this->postJson("/api/v1/items/{$item['id']}/photos", [
            'id' => $photo, 'photo' => UploadedFile::fake()->createWithContent('mehl.jpg', base64_decode(self::TINY_JPEG)),
        ])->assertCreated()->assertJsonPath('data.id', $photo);
        $this->getJson("{$base}/snapshot")->assertJsonPath('photos.0.id', $photo)->assertJsonPath('photos.0.item_id', $item['id']);
    }
}
