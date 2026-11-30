<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\BoxResource;
use App\Models\Box;
use App\Models\Cabinet;
use App\Models\Household;
use App\Services\Stock\Place;
use App\Services\Stock\StockKeeper;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class BoxController extends Controller
{
    /**
     * List the boxes of a household. `cabinet_id` or `parent_box_id` narrow
     * it to what stands directly in that place; `number` to one box.
     */
    public function index(Request $request, Household $household): AnonymousResourceCollection
    {
        $filters = $request->validate([
            'number' => ['nullable', 'integer', 'min:1'],
            'cabinet_id' => ['nullable', 'uuid'],
            'parent_box_id' => ['nullable', 'uuid'],
        ]);

        return BoxResource::collection(
            $household->boxes()
                ->when($filters['number'] ?? null, fn ($query, $number) => $query->where('number', $number))
                ->when($filters['cabinet_id'] ?? null, fn ($query, $id) => $query->where('cabinet_id', $id))
                ->when($filters['parent_box_id'] ?? null, fn ($query, $id) => $query->where('parent_box_id', $id))
                ->with('categories')
                ->orderBy('title')
                ->get(),
        );
    }

    /**
     * The boxes standing directly in a cabinet.
     */
    public function inCabinet(Cabinet $cabinet): AnonymousResourceCollection
    {
        return BoxResource::collection($cabinet->boxes()->with('categories')->orderBy('title')->get());
    }

    /**
     * The boxes sitting directly in a box.
     */
    public function inBox(Box $box): AnonymousResourceCollection
    {
        return BoxResource::collection($box->children()->with('categories')->orderBy('title')->get());
    }

    public function store(Request $request, Household $household): BoxResource
    {
        $data = $this->validated($request, true);
        $place = $this->place($request, $household);
        $chosen = $this->chosen($request, 'boxes', numbered: true);

        $box = DB::transaction(function () use ($request, $household, $data, $place, $chosen) {
            $box = $household->boxes()->create([
                ...(isset($chosen['id']) ? ['id' => $chosen['id']] : []),
                'number' => $household->numberFor($request->user(), $chosen['number'] ?? null),
                'title' => $data['title'],
                'description' => $data['description'] ?? '',
                'cabinet_id' => $place->cabinetId,
                'parent_box_id' => $place->boxId,
            ]);
            $this->syncCategories($box, $data['categories'] ?? []);

            return $box;
        });

        return new BoxResource($box->load('categories'));
    }

    public function show(Box $box): BoxResource
    {
        return new BoxResource($box->load('categories'));
    }

    public function update(Request $request, Box $box): BoxResource
    {
        $data = $this->validated($request, false);

        DB::transaction(function () use ($box, $data) {
            $box->update(array_map(fn ($value) => $value ?? '', collect($data)->except('categories')->all()));
            $this->syncCategories($box, $data['categories'] ?? null);
        });

        return new BoxResource($box->load('categories'));
    }

    /**
     * Move a box, with everything inside, to another place.
     *
     * @throws ValidationException when the box would end up inside itself
     */
    public function move(Request $request, Box $box): BoxResource
    {
        $place = $this->place($request, $box->household);
        $this->moveTo($box, $place);

        return new BoxResource($box->load('categories'));
    }

    /**
     * Delete a box. With `with_contents`, everything in it is deleted too;
     * otherwise its boxes and items stay without a place.
     */
    public function destroy(Request $request, Box $box, StockKeeper $stock): Response
    {
        $stock->deleteBox($box, $request->boolean('with_contents'));

        return response()->noContent();
    }

    /**
     * Take the whole box out of its place.
     *
     * @throws ValidationException
     */
    public function takeOut(Request $request, Box $box): Response
    {
        $data = $request->validate(['note' => ['nullable', 'string', 'max:500']]);

        DB::transaction(function () use ($request, $box, $data) {
            Box::query()->lockForUpdate()->find($box->id);
            if ($box->removals()->whereNull('returned_at')->exists()) {
                throw ValidationException::withMessages(['box' => __('stock.box_already_out')]);
            }
            $box->removals()->create(['user_id' => $request->user()->id, 'note' => trim($data['note'] ?? '')]);
        });

        return response()->noContent();
    }

    /**
     * Put the box back. With a place given, it goes there instead of where it was.
     *
     * @throws ValidationException
     */
    public function putBack(Request $request, Box $box): Response
    {
        $place = $request->hasAny(['cabinet_id', 'box_id']) ? $this->place($request, $box->household) : null;

        DB::transaction(function () use ($box, $place) {
            $closed = $box->removals()->whereNull('returned_at')->update(['returned_at' => now()]);
            if ($closed === 0) {
                throw ValidationException::withMessages(['box' => __('stock.box_not_out')]);
            }
            if ($place !== null) {
                $this->moveTo($box, $place);
            }
        });

        return response()->noContent();
    }

    /**
     * @throws ValidationException
     */
    private function moveTo(Box $box, Place $place): void
    {
        if ($place->boxId !== null && in_array($place->boxId, $box->selfAndDescendantIds(), true)) {
            throw ValidationException::withMessages(['box_id' => __('stock.box_into_itself')]);
        }
        $box->update(['cabinet_id' => $place->cabinetId, 'parent_box_id' => $place->boxId]);
    }

    /**
     * @return array<string, mixed>
     */
    private function validated(Request $request, bool $creating): array
    {
        return $request->validate([
            'title' => [$creating ? 'required' : 'sometimes', 'string', 'max:200'],
            'description' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'categories' => ['sometimes', 'array'],
            'categories.*' => ['string', 'max:100'],
        ]);
    }
}
