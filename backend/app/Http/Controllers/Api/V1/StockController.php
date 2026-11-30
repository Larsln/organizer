<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\RemovalReason;
use App\Http\Controllers\Controller;
use App\Http\Resources\BoxRemovalResource;
use App\Http\Resources\ItemLocationResource;
use App\Http\Resources\ItemResource;
use App\Http\Resources\RemovalResource;
use App\Models\Household;
use App\Models\Item;
use App\Models\Removal;
use App\Models\RemovalReturn;
use App\Services\Stock\OutLedger;
use App\Services\Stock\StockKeeper;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

/**
 * Where the pieces of an item are, and everything that changes it.
 */
class StockController extends Controller
{
    public function __construct(private readonly StockKeeper $stock) {}

    /**
     * Everything that is out of its place in a household right now.
     */
    public function out(Household $household): JsonResponse
    {
        $ledger = OutLedger::for($household);

        return response()->json([
            'removals' => RemovalResource::collection($ledger->removals->sortByDesc('removed_at')->values()),
            'boxes' => BoxRemovalResource::collection($ledger->boxes->sortByDesc('removed_at')->values()),
        ]);
    }

    /**
     * The pieces of one item that are out and expected back.
     */
    public function removals(Item $item): AnonymousResourceCollection
    {
        return RemovalResource::collection(
            OutLedger::for($item->household)->open($item->id)->sortByDesc('removed_at')->values(),
        );
    }

    /**
     * The places an item lies at.
     */
    public function locations(Item $item): AnonymousResourceCollection
    {
        return ItemLocationResource::collection($item->locations()->with(['cabinet', 'box'])->get());
    }

    /**
     * Add pieces to an item (a negative `delta` corrects the stock down).
     */
    public function adjust(Request $request, Item $item): ItemResource
    {
        $data = $request->validate(['delta' => ['required', 'integer', 'between:-1000000,1000000']]);
        $this->stock->changeStock($item, $data['delta']);

        return $this->fresh($item);
    }

    /**
     * Move pieces of an item from one of its places to another.
     */
    public function move(Request $request, Item $item): ItemResource
    {
        $data = $request->validate(['quantity' => ['required', 'integer', 'min:1']]);
        $from = $this->place($request, $item->household, 'from.');
        $to = $this->place($request, $item->household, 'to.');
        $this->stock->move($item, $data['quantity'], $from, $to);

        return $this->fresh($item);
    }

    /**
     * Take pieces out of a place.
     *
     * Without a reason they are expected back and the stock stays. With one
     * (consumed, gifted, sold, disposed, lost) they are gone and the stock
     * goes down. `hide_when_empty` decides along the way whether the item
     * leaves the lists once nothing is left.
     *
     * @throws ValidationException
     */
    public function takeOut(Request $request, Item $item): ItemResource
    {
        $data = $request->validate([
            'quantity' => ['required', 'integer', 'min:1'],
            'location_id' => ['nullable', 'uuid', Rule::exists('item_locations', 'id')->where('item_id', $item->id)],
            'reason' => ['nullable', Rule::enum(RemovalReason::class)],
            'note' => ['nullable', 'string', 'max:500'],
            'hide_when_empty' => ['nullable', 'boolean'],
        ]);
        $chosen = $this->chosen($request, 'removals');

        $location = isset($data['location_id']) ? $item->locations()->find($data['location_id']) : null;
        if ($location === null && $request->hasAny(['cabinet_id', 'box_id'])) {
            $place = $this->place($request, $item->household);
            $location = $item->locations->first(fn ($candidate) => $place->matches($candidate->cabinet_id, $candidate->box_id));
        }

        $this->stock->takeOut(
            $item, $data['quantity'], $location, $request->user(),
            isset($data['reason']) ? RemovalReason::from($data['reason']) : null, $data['note'] ?? '',
            $chosen['id'] ?? null,
        );
        if (isset($data['hide_when_empty'])) {
            $item->update(['hide_when_empty' => $data['hide_when_empty']]);
        }

        return $this->fresh($item);
    }

    /**
     * Put pieces back that were taken out.
     *
     * They return to where they came from, or to `to`. With a reason they
     * did not come back at all and are booked as gone.
     *
     * @throws ValidationException
     */
    public function putBack(Request $request, Item $item): ItemResource
    {
        $data = $request->validate([
            'quantity' => ['required', 'integer', 'min:1'],
            'removal_ids' => ['nullable', 'array'],
            'removal_ids.*' => ['uuid'],
            'reason' => ['nullable', Rule::enum(RemovalReason::class)],
            'note' => ['nullable', 'string', 'max:500'],
        ]);
        $to = $request->has('to') ? $this->place($request, $item->household, 'to.') : null;

        $this->stock->putBack(
            $item, $data['quantity'], $data['removal_ids'] ?? null, $request->user(), $to,
            isset($data['reason']) ? RemovalReason::from($data['reason']) : null, $data['note'] ?? '',
        );

        return $this->fresh($item);
    }

    /**
     * What happened to an item, newest first.
     *
     * Pieces that were out and then booked as gone show up as taken out and
     * as gone, not as put back in between.
     */
    public function history(Item $item): JsonResponse
    {
        $entries = [];
        foreach ($item->removals()->with('returns')->get() as $removal) {
            /** @var Removal $removal */
            $entries[] = [
                'kind' => $removal->permanent ? 'gone' : 'taken_out',
                'at' => $removal->removed_at,
                'quantity' => $removal->quantity,
                'reason' => $removal->reason,
                'note' => $removal->note,
            ];
            foreach ($removal->returns->where('written_off', false) as $return) {
                /** @var RemovalReturn $return */
                $entries[] = [
                    'kind' => 'returned',
                    'at' => $return->returned_at,
                    'quantity' => $return->quantity,
                    'reason' => null,
                    'note' => '',
                ];
            }
        }
        usort($entries, fn (array $a, array $b) => $b['at'] <=> $a['at']);

        return response()->json(['data' => $entries]);
    }

    private function fresh(Item $item): ItemResource
    {
        return new ItemResource($item->fresh(['locations', 'categories', 'tags']));
    }
}
