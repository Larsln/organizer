<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\CabinetResource;
use App\Models\Cabinet;
use App\Models\Household;
use App\Services\Stock\StockKeeper;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class CabinetController extends Controller
{
    /**
     * List the cabinets of a household. With `number`, only the one with that number.
     */
    public function index(Request $request, Household $household): AnonymousResourceCollection
    {
        $filters = $request->validate(['number' => ['nullable', 'integer', 'min:1']]);

        return CabinetResource::collection(
            $household->cabinets()
                ->when($filters['number'] ?? null, fn ($query, $number) => $query->where('number', $number))
                ->with('categories')
                ->orderBy('title')
                ->get(),
        );
    }

    public function store(Request $request, Household $household): CabinetResource
    {
        $data = $this->validated($request, true);
        $chosen = $this->chosen($request, 'cabinets', numbered: true);

        $cabinet = DB::transaction(function () use ($request, $household, $data, $chosen) {
            $cabinet = $household->cabinets()->create([
                ...(isset($chosen['id']) ? ['id' => $chosen['id']] : []),
                'number' => $household->numberFor($request->user(), $chosen['number'] ?? null),
                'title' => $data['title'],
                'description' => $data['description'] ?? '',
                'location' => $data['location'] ?? '',
            ]);
            $this->syncCategories($cabinet, $data['categories'] ?? []);

            return $cabinet;
        });

        return new CabinetResource($cabinet->load('categories'));
    }

    public function show(Cabinet $cabinet): CabinetResource
    {
        return new CabinetResource($cabinet->load('categories'));
    }

    public function update(Request $request, Cabinet $cabinet): CabinetResource
    {
        $data = $this->validated($request, false);

        DB::transaction(function () use ($cabinet, $data) {
            $cabinet->update(array_map(fn ($value) => $value ?? '', collect($data)->except('categories')->all()));
            $this->syncCategories($cabinet, $data['categories'] ?? null);
        });

        return new CabinetResource($cabinet->load('categories'));
    }

    /**
     * Delete a cabinet. With `with_contents`, everything in it is deleted
     * too; otherwise its boxes and items stay without a place.
     */
    public function destroy(Request $request, Cabinet $cabinet, StockKeeper $stock): Response
    {
        $stock->deleteCabinet($cabinet, $request->boolean('with_contents'));

        return response()->noContent();
    }

    /**
     * @return array<string, mixed>
     */
    private function validated(Request $request, bool $creating): array
    {
        return $request->validate([
            'title' => [$creating ? 'required' : 'sometimes', 'string', 'max:200'],
            'description' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'location' => ['sometimes', 'nullable', 'string', 'max:200'],
            'categories' => ['sometimes', 'array'],
            'categories.*' => ['string', 'max:100'],
        ]);
    }
}
