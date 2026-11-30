<?php

namespace Tests\Feature\Api;

use App\Models\Household;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class StockApiTest extends TestCase
{
    use RefreshDatabase;

    private Household $household;

    /** @var array<string, mixed> */
    private array $cabinet;

    /** @var array<string, mixed> */
    private array $item;

    protected function setUp(): void
    {
        parent::setUp();
        $this->household = $this->signInWithHousehold();
        $this->cabinet = $this->create($this->household, 'cabinets', ['title' => 'Regal']);
        $this->item = $this->create($this->household, 'items', ['title' => 'Schrauben', 'cabinet_id' => $this->cabinet['id'], 'quantity' => 5]);
    }

    private function url(string $action): string
    {
        return "/api/v1/items/{$this->item['id']}/{$action}";
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function out(): array
    {
        return $this->getJson($this->url('removals'))->assertOk()->json('data');
    }

    public function test_taking_out_for_a_while_keeps_the_stock(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 2, 'cabinet_id' => $this->cabinet['id'], 'note' => 'für Oma'])
            ->assertOk()
            ->assertJsonPath('data.quantity', 5);

        $out = $this->out();
        $this->assertCount(1, $out);
        $this->assertSame(2, $out[0]['quantity_out']);
        $this->assertSame('für Oma', $out[0]['note']);
        $this->assertSame('Regal', $out[0]['from_cabinet_title']);
        $this->assertSame($this->cabinet['id'], $out[0]['from_cabinet_id']);

        $this->getJson("/api/v1/households/{$this->household->id}/out")
            ->assertJsonCount(1, 'removals')
            ->assertJsonPath('removals.0.item_title', 'Schrauben')
            ->assertJsonPath('removals.0.item_quantity', 5)
            ->assertJsonCount(0, 'boxes');
    }

    public function test_not_more_can_be_taken_than_is_there(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 4])->assertOk();

        $this->postJson($this->url('take-out'), ['quantity' => 2])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('quantity');
        $this->postJson($this->url('take-out'), ['quantity' => 2, 'reason' => 'consumed'])->assertUnprocessable();
        $this->postJson($this->url('take-out'), ['quantity' => 1, 'reason' => 'consumed'])->assertOk()->assertJsonPath('data.quantity', 4);
    }

    public function test_taking_for_good_lowers_the_stock_and_keeps_the_place_at_zero(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 2, 'reason' => 'gifted', 'note' => 'Oma'])
            ->assertOk()
            ->assertJsonPath('data.quantity', 3);
        $this->assertSame([], $this->out());

        $this->postJson($this->url('take-out'), ['quantity' => 3, 'reason' => 'consumed'])
            ->assertOk()
            ->assertJsonPath('data.quantity', 0)
            ->assertJsonPath('data.cabinet_id', $this->cabinet['id']);

        $this->getJson("/api/v1/households/{$this->household->id}/items?cabinet_id={$this->cabinet['id']}")
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.place_quantity', 0);
        $this->postJson($this->url('take-out'), ['quantity' => 1, 'reason' => 'bogus'])->assertUnprocessable();
    }

    public function test_a_used_up_item_stays_as_empty_or_leaves_the_lists(): void
    {
        $lists = fn () => collect($this->getJson("/api/v1/cabinets/{$this->cabinet['id']}/items")->assertOk()->json('data'))->pluck('title')->all();
        $usedUp = fn () => collect($this->getJson("/api/v1/households/{$this->household->id}/items?used_up=1")->assertOk()->json('data'))->pluck('title')->all();
        $found = fn () => count($this->getJson("/api/v1/households/{$this->household->id}/search?q=Schrauben")->assertOk()->json('hits'));

        // The last pieces are used up: the item stays in its place, empty.
        $this->postJson($this->url('take-out'), ['quantity' => 5, 'cabinet_id' => $this->cabinet['id'], 'reason' => 'consumed'])
            ->assertOk()
            ->assertJsonPath('data.quantity', 0)
            ->assertJsonPath('data.hide_when_empty', false);
        $this->assertSame(['Schrauben'], $lists());
        $this->assertSame([], $usedUp());

        // Told to leave the lists, it is gone from them and from the search, but not deleted.
        $this->patchJson("/api/v1/items/{$this->item['id']}", ['hide_when_empty' => true])
            ->assertOk()
            ->assertJsonPath('data.title', 'Schrauben');
        $this->assertSame([], $lists());
        $this->assertSame(0, $found());
        $this->assertSame(['Schrauben'], $usedUp());
        $this->getJson("/api/v1/households/{$this->household->id}/items?number={$this->item['number']}")->assertJsonCount(1, 'data');

        // New stock brings it back.
        $this->postJson($this->url('stock'), ['delta' => 2])->assertOk();
        $this->assertSame(['Schrauben'], $lists());
        $this->assertSame(1, $found());
        $this->assertSame([], $usedUp());
    }

    public function test_taking_the_last_piece_can_decide_that_the_item_leaves_the_lists(): void
    {
        $this->postJson($this->url('take-out'), [
            'quantity' => 5, 'cabinet_id' => $this->cabinet['id'], 'reason' => 'gifted', 'hide_when_empty' => true,
        ])->assertOk()->assertJsonPath('data.hide_when_empty', true);

        $this->getJson("/api/v1/cabinets/{$this->cabinet['id']}/items")->assertJsonCount(0, 'data');
        // Pieces that are only out for a while never make an item leave.
        $other = $this->create($this->household, 'items', ['title' => 'Hammer', 'cabinet_id' => $this->cabinet['id'], 'hide_when_empty' => true]);
        $this->postJson("/api/v1/items/{$other['id']}/take-out", ['quantity' => 1, 'cabinet_id' => $this->cabinet['id']])->assertOk();
        $this->getJson("/api/v1/cabinets/{$this->cabinet['id']}/items")->assertJsonCount(1, 'data');
    }

    public function test_new_items_start_with_what_the_household_chose(): void
    {
        $this->assertFalse($this->item['hide_when_empty']);

        $this->patchJson("/api/v1/households/{$this->household->id}", ['hide_empty_items' => true])
            ->assertOk()
            ->assertJsonPath('data.hide_empty_items', true)
            ->assertJsonPath('data.name', $this->household->name);

        $this->assertTrue($this->create($this->household, 'items', ['title' => 'Kerzen'])['hide_when_empty']);
        $this->assertFalse($this->create($this->household, 'items', ['title' => 'Salz', 'hide_when_empty' => false])['hide_when_empty']);
    }

    public function test_putting_back_closes_the_oldest_removals_first(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 2])->assertOk();
        $this->travel(1)->minutes();
        $this->postJson($this->url('take-out'), ['quantity' => 2])->assertOk();

        $this->postJson($this->url('put-back'), ['quantity' => 3])->assertOk()->assertJsonPath('data.quantity', 5);

        $out = $this->out();
        $this->assertCount(1, $out);
        $this->assertSame(1, $out[0]['quantity_out']);

        $this->postJson($this->url('put-back'), ['quantity' => 2])->assertUnprocessable()->assertJsonValidationErrors('quantity');
        $this->postJson($this->url('put-back'), ['quantity' => 1, 'removal_ids' => [$out[0]['id']]])->assertOk();
        $this->assertSame([], $this->out());
    }

    public function test_pieces_can_be_put_back_somewhere_else(): void
    {
        $box = $this->create($this->household, 'boxes', ['title' => 'Kiste']);
        $this->postJson($this->url('take-out'), ['quantity' => 2])->assertOk();

        $this->postJson($this->url('put-back'), ['quantity' => 2, 'to' => ['box_id' => $box['id']]])
            ->assertOk()
            ->assertJsonPath('data.quantity', 5);

        $locations = $this->getJson($this->url('locations'))->assertJsonCount(2, 'data')->json('data');
        $this->assertSame([3, 2], array_column($locations, 'quantity'));
        $this->assertSame(['Regal', 'Kiste'], array_column($locations, 'place_title'));
        $this->assertSame($box['number'], $locations[1]['place_number']);
    }

    public function test_writing_off_books_pieces_as_gone_without_a_return_in_the_history(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 2])->assertOk();
        $this->travel(1)->minutes();

        $this->postJson($this->url('put-back'), ['quantity' => 2, 'reason' => 'lost', 'note' => 'im Garten'])
            ->assertOk()
            ->assertJsonPath('data.quantity', 3);
        $this->assertSame([], $this->out());

        $history = $this->getJson($this->url('history'))->assertOk()->json('data');
        $this->assertSame(['gone', 'taken_out'], array_column($history, 'kind'));
        $this->assertSame('lost', $history[0]['reason']);
        $this->assertSame('im Garten', $history[0]['note']);
        $this->assertSame(2, $history[0]['quantity']);
    }

    public function test_the_history_lists_what_happened_newest_first(): void
    {
        $this->postJson($this->url('take-out'), ['quantity' => 2])->assertOk();
        $this->travel(1)->minutes();
        $this->postJson($this->url('put-back'), ['quantity' => 1])->assertOk();
        $this->travel(1)->minutes();
        $this->postJson($this->url('take-out'), ['quantity' => 1, 'reason' => 'sold', 'note' => 'Nachbar'])->assertOk();

        $history = $this->getJson($this->url('history'))->json('data');
        $this->assertSame(['gone', 'returned', 'taken_out'], array_column($history, 'kind'));
        $this->assertSame([1, 1, 2], array_column($history, 'quantity'));
        $this->assertSame('sold', $history[0]['reason']);
    }

    public function test_stock_is_refilled_and_corrected(): void
    {
        $this->postJson($this->url('stock'), ['delta' => 3])->assertOk()->assertJsonPath('data.quantity', 8);
        $this->postJson($this->url('stock'), ['delta' => -2])->assertOk()->assertJsonPath('data.quantity', 6);
        $this->postJson($this->url('stock'), ['delta' => -100])->assertOk()->assertJsonPath('data.quantity', 0);
    }

    public function test_pieces_move_between_places(): void
    {
        $box = $this->create($this->household, 'boxes', ['title' => 'Kiste']);
        $from = ['cabinet_id' => $this->cabinet['id']];

        $this->postJson($this->url('move'), ['quantity' => 2, 'from' => $from, 'to' => ['box_id' => $box['id']]])
            ->assertOk()
            ->assertJsonPath('data.quantity', 5)
            ->assertJsonPath('data.cabinet_id', $this->cabinet['id']);
        $this->getJson($this->url('locations'))->assertJsonCount(2, 'data');
        $this->getJson("/api/v1/households/{$this->household->id}/items?box_id={$box['id']}")->assertJsonPath('data.0.place_quantity', 2);

        // Moving more to a place that already has some adds to it.
        $this->postJson($this->url('move'), ['quantity' => 1, 'from' => $from, 'to' => ['box_id' => $box['id']]])->assertOk();
        $this->assertSame([2, 3], array_column($this->getJson($this->url('locations'))->json('data'), 'quantity'));

        // Moving everything leaves one place, without a fixed place when none is named.
        $this->postJson($this->url('move'), ['quantity' => 5, 'from' => $from, 'to' => []])
            ->assertOk()
            ->assertJsonPath('data.cabinet_id', null)
            ->assertJsonPath('data.box_id', null);
        $this->getJson($this->url('locations'))->assertJsonCount(1, 'data')->assertJsonPath('data.0.quantity', 5);
    }

    public function test_a_whole_box_is_taken_out_and_put_back(): void
    {
        $box = $this->create($this->household, 'boxes', ['title' => 'Kiste', 'cabinet_id' => $this->cabinet['id']]);
        $other = $this->create($this->household, 'cabinets', ['title' => 'Kommode']);

        $this->postJson("/api/v1/boxes/{$box['id']}/put-back")->assertUnprocessable();
        $this->postJson("/api/v1/boxes/{$box['id']}/take-out", ['note' => 'Umzug'])->assertNoContent();
        $this->postJson("/api/v1/boxes/{$box['id']}/take-out")->assertUnprocessable();

        $this->getJson("/api/v1/households/{$this->household->id}/out")
            ->assertJsonCount(1, 'boxes')
            ->assertJsonPath('boxes.0.box_id', $box['id'])
            ->assertJsonPath('boxes.0.box_title', 'Kiste');

        $this->postJson("/api/v1/boxes/{$box['id']}/put-back", ['cabinet_id' => $other['id']])->assertNoContent();
        $this->getJson("/api/v1/households/{$this->household->id}/out")->assertJsonCount(0, 'boxes');
        $this->getJson("/api/v1/boxes/{$box['id']}")->assertJsonPath('data.cabinet_id', $other['id']);
    }
}
