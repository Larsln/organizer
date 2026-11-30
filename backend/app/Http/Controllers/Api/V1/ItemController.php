<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ItemResource;
use App\Models\Box;
use App\Models\Cabinet;
use App\Models\Household;
use App\Models\Item;
use App\Models\ItemLocation;
use App\Services\Photos\PhotoStore;
use App\Services\Stock\StockKeeper;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class ItemController extends Controller
{
    private const WITH = ['locations', 'categories', 'tags'];

    /**
     * List items of a household.
     *
     * `box_id`, `cabinet_id` or `loose` list what lies at that place, each
     * item with the number of pieces there; used-up items that leave the
     * lists are not among them. `number` and `barcode` find items by their
     * label or product code, `used_up` lists the ones that left the lists.
     */
    public function index(Request $request, Household $household): AnonymousResourceCollection
    {
        $filters = $request->validate([
            'number' => ['nullable', 'integer', 'min:1'],
            'barcode' => ['nullable', 'string', 'max:200'],
            'cabinet_id' => ['nullable', 'uuid'],
            'box_id' => ['nullable', 'uuid'],
            'loose' => ['nullable', 'boolean'],
            'used_up' => ['nullable', 'boolean'],
        ]);

        if (isset($filters['box_id']) || isset($filters['cabinet_id']) || $request->boolean('loose')) {
            return $this->at($household, $filters['cabinet_id'] ?? null, $filters['box_id'] ?? null);
        }

        return ItemResource::collection(
            $household->items()
                ->when($filters['number'] ?? null, fn ($query, $number) => $query->where('number', $number))
                ->when($filters['barcode'] ?? null, fn ($query, $barcode) => $query->where('external_barcode', $barcode))
                ->when($request->boolean('used_up'), fn ($query) => $query->usedUp())
                ->with(self::WITH)
                ->orderBy('title')
                ->get(),
        );
    }

    /**
     * The items lying directly in a cabinet.
     */
    public function inCabinet(Cabinet $cabinet): AnonymousResourceCollection
    {
        return $this->at($cabinet->household, $cabinet->id, null);
    }

    /**
     * The items lying in a box.
     */
    public function inBox(Box $box): AnonymousResourceCollection
    {
        return $this->at($box->household, null, $box->id);
    }

    /**
     * The items at one place (or at no fixed place), each with the number of pieces there.
     */
    private function at(Household $household, ?string $cabinetId, ?string $boxId): AnonymousResourceCollection
    {
        $atPlace = ItemLocation::query()
            ->whereHas('item', fn ($query) => $query->where('household_id', $household->id))
            ->when(
                $boxId !== null,
                fn ($query) => $query->where('box_id', $boxId),
                fn ($query) => $query->whereNull('box_id')->when(
                    $cabinetId !== null,
                    fn ($query) => $query->where('cabinet_id', $cabinetId),
                    fn ($query) => $query->whereNull('cabinet_id'),
                ),
            )
            ->selectRaw('item_id, sum(quantity) as pieces')
            ->groupBy('item_id')
            ->pluck('pieces', 'item_id');

        $items = $household->items()->listed()->whereKey($atPlace->keys())->with(self::WITH)->orderBy('title')->get()
            ->each(fn (Item $item) => $item->setAttribute('place_quantity', (int) $atPlace[$item->id]));

        return ItemResource::collection($items);
    }

    /**
     * Create an item with its first pieces at a place.
     */
    public function store(Request $request, Household $household, StockKeeper $stock): ItemResource
    {
        $data = $request->validate([
            'title' => ['required', 'string', 'max:200'],
            'description' => ['nullable', 'string', 'max:5000'],
            'external_barcode' => ['nullable', 'string', 'max:200'],
            'quantity' => ['nullable', 'integer', 'min:0', 'max:1000000'],
            'hide_when_empty' => ['nullable', 'boolean'],
            'categories' => ['sometimes', 'array'],
            'categories.*' => ['string', 'max:100'],
        ]);
        $place = $this->place($request, $household);
        $chosen = $this->chosen($request, 'items', numbered: true);

        $item = DB::transaction(function () use ($request, $household, $data, $place, $stock, $chosen) {
            $item = $stock->createItem(
                $household,
                [...$data, ...$chosen, 'number' => $household->numberFor($request->user(), $chosen['number'] ?? null)],
                $data['quantity'] ?? 1,
                $place,
            );
            $this->syncCategories($item, $data['categories'] ?? []);

            return $item;
        });

        return new ItemResource($item->load(self::WITH));
    }

    public function show(Item $item): ItemResource
    {
        return new ItemResource($item->load(self::WITH));
    }

    public function update(Request $request, Item $item): ItemResource
    {
        $data = $request->validate([
            'title' => ['sometimes', 'string', 'max:200'],
            'description' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'external_barcode' => ['sometimes', 'nullable', 'string', 'max:200'],
            'hide_when_empty' => ['sometimes', 'boolean'],
            'categories' => ['sometimes', 'array'],
            'categories.*' => ['string', 'max:100'],
            'tags' => ['sometimes', 'array'],
            'tags.*' => ['string', 'max:100'],
        ]);

        DB::transaction(function () use ($item, $data) {
            $item->update(array_map(fn ($value) => $value ?? '', collect($data)->except(['categories', 'tags'])->all()));
            $this->syncCategories($item, $data['categories'] ?? null);
            if (isset($data['tags'])) {
                $item->tags()->sync(
                    $item->household->tags()->whereIn('name', $data['tags'])->pluck('id'),
                );
            }
        });

        return new ItemResource($item->load(self::WITH));
    }

    public function destroy(Item $item, PhotoStore $photos): Response
    {
        $item->delete();
        $photos->forgetItems($item->household_id, [$item->id]);

        return response()->noContent();
    }
}
