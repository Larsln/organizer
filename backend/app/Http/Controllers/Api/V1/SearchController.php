<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\BoxResource;
use App\Http\Resources\CabinetResource;
use App\Http\Resources\ItemResource;
use App\Models\Household;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SearchController extends Controller
{
    /**
     * Search cabinets, boxes and items of a household by title.
     *
     * `number` is what the query stands for when read as a label code; things
     * with that number come first. `direct` says whether the code names
     * exactly one thing and nothing else matched, so the client can open it.
     */
    public function __invoke(Request $request, Household $household): JsonResponse
    {
        $data = $request->validate([
            'q' => ['required', 'string', 'max:200'],
            'number' => ['nullable', 'integer', 'min:1'],
        ]);
        $pattern = '%'.addcslashes(trim($data['q']), '%_\\').'%';
        $number = isset($data['number']) ? (int) $data['number'] : null;

        $find = fn ($query, int $limit, array $with) => $query
            ->where(fn ($where) => $where
                ->whereLike('title', $pattern)
                ->when($number, fn ($where) => $where->orWhere('number', $number)))
            ->with($with)
            ->orderByRaw('number = ? desc', [$number ?? 0])
            ->orderBy('title')
            ->limit($limit)
            ->get();

        $cabinets = $find($household->cabinets(), 9, ['categories']);
        $boxes = $find($household->boxes(), 9, ['categories']);
        $items = $find($household->items()->listed(), 13, ['locations', 'categories', 'tags']);

        $hits = [
            ...$cabinets->map(fn ($cabinet) => ['kind' => 'cabinet', 'by_code' => $cabinet->number === $number, 'cabinet' => new CabinetResource($cabinet)]),
            ...$boxes->map(fn ($box) => ['kind' => 'box', 'by_code' => $box->number === $number, 'box' => new BoxResource($box)]),
            ...$items->map(fn ($item) => ['kind' => 'item', 'by_code' => $item->number === $number, 'item' => new ItemResource($item)]),
        ];
        usort($hits, fn (array $a, array $b) => $b['by_code'] <=> $a['by_code']);

        return response()->json([
            'hits' => $hits,
            'direct' => count($hits) === 1 && $hits[0]['by_code'],
        ]);
    }
}
