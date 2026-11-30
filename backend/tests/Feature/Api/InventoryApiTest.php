<?php

namespace Tests\Feature\Api;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class InventoryApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_cabinets_boxes_and_items_share_one_counter_per_household(): void
    {
        $household = $this->signInWithHousehold();
        $other = $this->householdOf(auth()->user(), 'Keller');

        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal', 'location' => 'Flur']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste', 'cabinet_id' => $cabinet['id']]);
        $item = $this->create($household, 'items', ['title' => 'Hammer', 'box_id' => $box['id'], 'quantity' => 3]);
        $elsewhere = $this->create($other, 'cabinets', ['title' => 'Kellerregal']);

        $this->assertSame([1, 2, 3, 1], [$cabinet['number'], $box['number'], $item['number'], $elsewhere['number']]);
        $this->assertSame('Flur', $cabinet['location']);
        $this->assertSame($cabinet['id'], $box['cabinet_id']);
        $this->assertSame(3, $item['quantity']);
        $this->assertSame($box['id'], $item['box_id']);
        $this->assertNull($item['cabinet_id']);
    }

    public function test_contents_are_listed_by_place(): void
    {
        $household = $this->signInWithHousehold();
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste', 'cabinet_id' => $cabinet['id']]);
        $inner = $this->create($household, 'boxes', ['title' => 'Dose', 'box_id' => $box['id']]);
        $this->create($household, 'boxes', ['title' => 'Lose Kiste']);
        $this->create($household, 'items', ['title' => 'Im Schrank', 'cabinet_id' => $cabinet['id'], 'quantity' => 2]);
        $this->create($household, 'items', ['title' => 'In der Kiste', 'box_id' => $box['id']]);
        $this->create($household, 'items', ['title' => 'Irgendwo']);

        $base = "/api/v1/households/{$household->id}";
        $this->getJson("{$base}/boxes?cabinet_id={$cabinet['id']}")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'Kiste');
        $this->getJson("{$base}/boxes?parent_box_id={$box['id']}")->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $inner['id']);
        $this->getJson("{$base}/boxes")->assertJsonCount(3, 'data');
        $this->getJson("{$base}/items?cabinet_id={$cabinet['id']}")
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.title', 'Im Schrank')
            ->assertJsonPath('data.0.place_quantity', 2);
        $this->getJson("{$base}/items?box_id={$box['id']}")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'In der Kiste');
        $this->getJson("/api/v1/cabinets/{$cabinet['id']}/boxes")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'Kiste');
        $this->getJson("/api/v1/cabinets/{$cabinet['id']}/items")->assertJsonCount(1, 'data')->assertJsonPath('data.0.place_quantity', 2);
        $this->getJson("/api/v1/boxes/{$box['id']}/boxes")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'Dose');
        $this->getJson("/api/v1/boxes/{$box['id']}/items")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'In der Kiste');
        $this->getJson("{$base}/items?loose=1")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'Irgendwo');
        $this->getJson("{$base}/items?number=6")->assertJsonCount(1, 'data')->assertJsonPath('data.0.title', 'In der Kiste');
        $this->getJson("{$base}/cabinets?number=1")->assertJsonCount(1, 'data');
        $this->getJson("{$base}/cabinets?number=2")->assertJsonCount(0, 'data');
    }

    public function test_things_are_edited(): void
    {
        $household = $this->signInWithHousehold();
        $this->create($household, 'categories', ['name' => 'Werkzeug']);
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste']);
        $item = $this->create($household, 'items', ['title' => 'Hammer', 'external_barcode' => '4001234567890']);

        $this->patchJson("/api/v1/cabinets/{$cabinet['id']}", ['title' => 'Großes Regal', 'location' => 'Keller', 'categories' => ['Werkzeug']])
            ->assertOk()
            ->assertJsonPath('data.title', 'Großes Regal')
            ->assertJsonPath('data.location', 'Keller')
            ->assertJsonPath('data.categories', ['Werkzeug']);
        $this->patchJson("/api/v1/boxes/{$box['id']}", ['description' => null])->assertOk()->assertJsonPath('data.description', '');
        $this->patchJson("/api/v1/items/{$item['id']}", ['title' => 'Schlosserhammer', 'categories' => ['Werkzeug', 'Unbekannt']])
            ->assertOk()
            ->assertJsonPath('data.title', 'Schlosserhammer')
            ->assertJsonPath('data.categories', ['Werkzeug'])
            ->assertJsonPath('data.external_barcode', '4001234567890');
        // Leaving the categories out keeps them.
        $this->patchJson("/api/v1/items/{$item['id']}", ['description' => 'schwer'])->assertJsonPath('data.categories', ['Werkzeug']);
        $this->getJson("/api/v1/households/{$household->id}/items?barcode=4001234567890")->assertJsonCount(1, 'data');

        $this->deleteJson("/api/v1/items/{$item['id']}")->assertNoContent();
        $this->getJson("/api/v1/items/{$item['id']}")->assertNotFound();
    }

    public function test_a_box_moves_with_its_contents_but_never_into_itself(): void
    {
        $household = $this->signInWithHousehold();
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste']);
        $inner = $this->create($household, 'boxes', ['title' => 'Dose', 'box_id' => $box['id']]);
        $innermost = $this->create($household, 'boxes', ['title' => 'Tütchen', 'box_id' => $inner['id']]);

        $this->postJson("/api/v1/boxes/{$box['id']}/move", ['cabinet_id' => $cabinet['id']])
            ->assertOk()
            ->assertJsonPath('data.cabinet_id', $cabinet['id']);
        $this->getJson("/api/v1/boxes/{$inner['id']}")->assertJsonPath('data.parent_box_id', $box['id']);

        $this->postJson("/api/v1/boxes/{$box['id']}/move", ['box_id' => $innermost['id']])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('box_id');
        $this->postJson("/api/v1/boxes/{$box['id']}/move", ['box_id' => $box['id']])->assertUnprocessable();

        $this->postJson("/api/v1/boxes/{$inner['id']}/move", [])->assertOk()
            ->assertJsonPath('data.parent_box_id', null)
            ->assertJsonPath('data.cabinet_id', null);
    }

    public function test_deleting_a_place_keeps_or_deletes_what_is_in_it(): void
    {
        $household = $this->signInWithHousehold();
        $base = "/api/v1/households/{$household->id}";
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $box = $this->create($household, 'boxes', ['title' => 'Kiste', 'cabinet_id' => $cabinet['id']]);
        $inner = $this->create($household, 'boxes', ['title' => 'Dose', 'box_id' => $box['id']]);
        $this->create($household, 'items', ['title' => 'Im Schrank', 'cabinet_id' => $cabinet['id']]);
        $this->create($household, 'items', ['title' => 'In der Dose', 'box_id' => $inner['id']]);
        $kept = $this->create($household, 'items', ['title' => 'Bleibt']);

        $keeping = $this->create($household, 'cabinets', ['title' => 'Kommode']);
        $loose = $this->create($household, 'items', ['title' => 'Wird lose', 'cabinet_id' => $keeping['id'], 'quantity' => 4]);
        $this->deleteJson("/api/v1/cabinets/{$keeping['id']}")->assertNoContent();
        $this->getJson("/api/v1/items/{$loose['id']}")->assertOk()->assertJsonPath('data.quantity', 4)->assertJsonPath('data.cabinet_id', null);

        $this->deleteJson("/api/v1/cabinets/{$cabinet['id']}?with_contents=1")->assertNoContent();

        $this->getJson("{$base}/cabinets")->assertJsonCount(0, 'data');
        $this->getJson("{$base}/boxes")->assertJsonCount(0, 'data');
        $titles = $this->getJson("{$base}/items")->json('data.*.title');
        $this->assertSame(['Bleibt', 'Wird lose'], $titles);
        $this->assertSame($kept['id'], $this->getJson("{$base}/items")->json('data.0.id'));
    }

    public function test_search_finds_by_title_and_by_label_code(): void
    {
        $household = $this->signInWithHousehold();
        $base = "/api/v1/households/{$household->id}";
        $this->create($household, 'cabinets', ['title' => 'Werkzeugschrank']);
        $this->create($household, 'boxes', ['title' => 'Kiste 100%']);
        $this->create($household, 'items', ['title' => 'Werkzeugkoffer']);

        $this->getJson("{$base}/search?q=werkzeug")
            ->assertOk()
            ->assertJsonCount(2, 'hits')
            ->assertJsonPath('hits.0.kind', 'cabinet')
            ->assertJsonPath('hits.1.item.title', 'Werkzeugkoffer')
            ->assertJsonPath('direct', false);
        // Characters that mean something in a pattern are searched as they are.
        $this->getJson("{$base}/search?q=".urlencode('100%'))->assertJsonCount(1, 'hits');
        $this->getJson("{$base}/search?q=".urlencode('%'))->assertJsonCount(1, 'hits');
        $this->getJson("{$base}/search?q=_")->assertJsonCount(0, 'hits');

        $this->getJson("{$base}/search?q=3&number=3")
            ->assertJsonCount(1, 'hits')
            ->assertJsonPath('hits.0.kind', 'item')
            ->assertJsonPath('direct', true);
        $this->getJson("{$base}/search?q=K&number=20")->assertJsonCount(3, 'hits')->assertJsonPath('direct', false);
    }
}
