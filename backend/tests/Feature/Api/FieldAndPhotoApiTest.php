<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FieldAndPhotoApiTest extends TestCase
{
    use RefreshDatabase;

    /** A valid JPEG of one pixel. */
    private const TINY_JPEG = '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=';

    public function test_an_item_carries_values_for_the_properties_of_its_household(): void
    {
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Farbe']);
        $volume = $this->create($household, 'fields', ['name' => 'Volumen', 'kind' => 'number', 'unit' => 'l']);
        $note = $this->create($household, 'fields', ['name' => 'Farbton', 'kind' => 'text']);
        $open = $this->create($household, 'fields', ['name' => 'Angebrochen', 'kind' => 'boolean']);

        // The same name again is the same property.
        $again = $this->postJson("/api/v1/households/{$household->id}/fields", ['name' => 'volumen', 'kind' => 'text'])->json('data');
        $this->assertSame($volume['id'], $again['id']);
        $this->getJson("/api/v1/households/{$household->id}/fields")->assertJsonCount(3, 'data');

        $base = "/api/v1/items/{$item['id']}/fields";
        $this->putJson("{$base}/{$volume['id']}", ['value' => 2.5])->assertOk()->assertJsonPath('data.number', 2.5);
        $this->putJson("{$base}/{$volume['id']}", ['value' => 'viel'])->assertUnprocessable();
        $this->putJson("{$base}/{$note['id']}", ['value' => 'Ocker'])->assertOk()->assertJsonPath('data.text', 'Ocker');
        $this->putJson("{$base}/{$open['id']}", ['value' => false])->assertOk()->assertJsonPath('data.boolean', false);
        $this->putJson("{$base}/{$volume['id']}", ['value' => 3])->assertOk();

        $values = $this->getJson($base)->assertOk()->json('values');
        $this->assertSame(['Angebrochen', 'Farbton', 'Volumen'], array_column(array_column($values, 'field'), 'name'));
        $this->assertSame(3, $values[2]['number']);
        $this->assertSame('l', $values[2]['field']['unit']);

        $this->deleteJson("{$base}/{$note['id']}")->assertNoContent();
        $this->getJson($base)->assertJsonCount(2, 'values');
    }

    public function test_a_category_can_ask_for_a_property(): void
    {
        $household = $this->signInWithHousehold();
        $this->create($household, 'categories', ['name' => 'Lebensmittel']);
        $field = $this->create($household, 'fields', ['name' => 'Gewicht', 'kind' => 'number', 'unit' => 'g']);
        $item = $this->create($household, 'items', ['title' => 'Mehl', 'categories' => ['Lebensmittel']]);
        $plain = $this->create($household, 'items', ['title' => 'Hammer']);

        $this->postJson("/api/v1/fields/{$field['id']}/categories", ['categories' => ['Lebensmittel']])->assertNoContent();
        $this->postJson("/api/v1/fields/{$field['id']}/categories", ['categories' => ['Lebensmittel']])->assertNoContent();

        $this->getJson("/api/v1/items/{$item['id']}/fields")->assertJsonCount(1, 'wanted')->assertJsonPath('wanted.0.name', 'Gewicht');
        $this->getJson("/api/v1/items/{$plain['id']}/fields")->assertJsonCount(0, 'wanted');
    }

    public function test_best_before_dates_feed_what_expires_soon(): void
    {
        $household = $this->signInWithHousehold();
        $milk = $this->create($household, 'items', ['title' => 'Milch']);
        $rice = $this->create($household, 'items', ['title' => 'Reis']);
        $old = $this->create($household, 'items', ['title' => 'Joghurt']);

        $this->putJson("/api/v1/items/{$milk['id']}/best-before", ['date' => today()->addDays(5)->format('Y-m-d'), 'field_name' => 'Haltbar bis'])->assertNoContent();
        $this->putJson("/api/v1/items/{$rice['id']}/best-before", ['date' => today()->addDays(400)->format('Y-m-d'), 'field_name' => 'Haltbar bis'])->assertNoContent();
        $this->putJson("/api/v1/items/{$old['id']}/best-before", ['date' => today()->subDays(2)->format('Y-m-d'), 'field_name' => 'Haltbar bis'])->assertNoContent();

        $this->getJson("/api/v1/households/{$household->id}/fields")
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.role', 'expiry')
            ->assertJsonPath('data.0.kind', 'date');
        $this->getJson("/api/v1/households/{$household->id}/expiring")
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.title', 'Joghurt')
            ->assertJsonPath('data.1.title', 'Milch')
            ->assertJsonPath('data.1.date', today()->addDays(5)->format('Y-m-d'));
        $this->getJson("/api/v1/households/{$household->id}/expiring?days=500")->assertJsonCount(3, 'data');
        $this->getJson("/api/v1/items/{$milk['id']}/fields")->assertJsonPath('values.0.date', today()->addDays(5)->format('Y-m-d'));
    }

    public function test_the_photos_of_an_item_can_be_arranged(): void
    {
        Storage::fake();
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Vase']);
        $add = fn (): string => $this->postJson("/api/v1/items/{$item['id']}/photos", [
            'photo' => UploadedFile::fake()->createWithContent('vase.jpg', base64_decode(self::TINY_JPEG)),
        ])->assertCreated()->json('data.id');
        [$first, $second, $third] = [$add(), $add(), $add()];
        $order = fn (): array => $this->getJson("/api/v1/items/{$item['id']}/photos")->json('data.*.id');

        $this->assertSame([$first, $second, $third], $order());

        // The named ones come first, in the given order; the rest keeps its order.
        $this->putJson("/api/v1/items/{$item['id']}/photos/order", ['ids' => [$third, $first]])->assertNoContent();
        $this->assertSame([$third, $first, $second], $order());

        // A new photo goes to the end; an id of another item changes nothing.
        $fourth = $add();
        $this->putJson("/api/v1/items/{$item['id']}/photos/order", ['ids' => [fake()->uuid(), $second]])->assertNoContent();
        $this->assertSame([$second, $third, $first, $fourth], $order());
    }

    public function test_photos_are_private_and_served_through_signed_links(): void
    {
        Storage::fake();
        $household = $this->signInWithHousehold();
        $item = $this->create($household, 'items', ['title' => 'Vase']);

        $photo = $this->postJson("/api/v1/items/{$item['id']}/photos", ['photo' => UploadedFile::fake()->createWithContent('vase.jpg', base64_decode(self::TINY_JPEG))])
            ->assertCreated()
            ->json('data');
        $this->postJson("/api/v1/items/{$item['id']}/photos", ['photo' => UploadedFile::fake()->create('notes.pdf', 10)])->assertUnprocessable();
        $this->assertCount(1, Storage::allFiles("photos/{$household->id}/{$item['id']}"));
        $this->getJson("/api/v1/items/{$item['id']}/photos")->assertJsonCount(1, 'data');

        // The link works without a token; without its signature it does not.
        $this->app['auth']->forgetGuards();
        $this->get($photo['url'])->assertOk()->assertHeader('Content-Type', 'image/jpeg');
        $this->get(strtok($photo['url'], '?'))->assertForbidden();

        Sanctum::actingAs(User::factory()->create());
        $this->deleteJson("/api/v1/photos/{$photo['id']}")->assertNotFound();

        Sanctum::actingAs($household->users()->first());
        $this->deleteJson("/api/v1/photos/{$photo['id']}")->assertNoContent();
        $this->assertCount(0, Storage::allFiles('photos'));
    }

    public function test_photos_do_not_outlive_what_they_show(): void
    {
        Storage::fake();
        $household = $this->signInWithHousehold();
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $photo = ['photo' => UploadedFile::fake()->createWithContent('a.jpg', base64_decode(self::TINY_JPEG))];
        $single = $this->create($household, 'items', ['title' => 'Vase']);
        $inCabinet = $this->create($household, 'items', ['title' => 'Schale', 'cabinet_id' => $cabinet['id']]);
        $kept = $this->create($household, 'items', ['title' => 'Krug']);
        foreach ([$single, $inCabinet, $kept] as $item) {
            $this->postJson("/api/v1/items/{$item['id']}/photos", $photo)->assertCreated();
        }
        $this->assertCount(3, Storage::allFiles('photos'));

        $this->deleteJson("/api/v1/items/{$single['id']}")->assertNoContent();
        $this->assertCount(2, Storage::allFiles('photos'));

        $this->deleteJson("/api/v1/cabinets/{$cabinet['id']}?with_contents=1")->assertNoContent();
        $this->assertCount(1, Storage::allFiles("photos/{$household->id}/{$kept['id']}"));
        $this->assertCount(1, Storage::allFiles('photos'));

        $this->deleteJson("/api/v1/households/{$household->id}")->assertNoContent();
        $this->assertCount(0, Storage::allFiles('photos'));
    }
}
