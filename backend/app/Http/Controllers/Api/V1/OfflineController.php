<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\BoxRemovalResource;
use App\Http\Resources\BoxResource;
use App\Http\Resources\CabinetResource;
use App\Http\Resources\FieldDefinitionResource;
use App\Http\Resources\HouseholdResource;
use App\Http\Resources\ItemLocationResource;
use App\Http\Resources\ItemPhotoResource;
use App\Http\Resources\ItemResource;
use App\Http\Resources\LabelResource;
use App\Http\Resources\RemovalResource;
use App\Models\Household;
use App\Models\Item;
use App\Models\ItemFieldValue;
use App\Models\ItemPhoto;
use App\Services\Stock\OutLedger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * What a device needs to work without a connection: a copy of the household
 * and label numbers it may hand out on its own.
 */
class OfflineController extends Controller
{
    /**
     * Everything in a household in one answer, for a device to keep.
     *
     * What happened to items in the past is not part of it; that list only grows.
     */
    public function snapshot(Household $household): JsonResponse
    {
        $ledger = OutLedger::for($household);
        $items = $household->items()
            ->with(['locations.cabinet:id,title,number', 'locations.box:id,title,number', 'categories', 'tags'])
            ->orderBy('title')
            ->get();
        $fields = $household->fieldDefinitions()->orderBy('name')->get();

        return response()->json([
            'household' => new HouseholdResource($household),
            'cabinets' => CabinetResource::collection($household->cabinets()->with('categories')->orderBy('title')->get()),
            'boxes' => BoxResource::collection($household->boxes()->with('categories')->orderBy('title')->get()),
            'items' => ItemResource::collection($items),
            // Per item in the order the places were created; the first is the item's main place.
            'locations' => ItemLocationResource::collection($items->flatMap(fn (Item $item) => $item->locations)),
            'removals' => RemovalResource::collection($ledger->removals->values()),
            'box_removals' => BoxRemovalResource::collection($ledger->boxes->values()),
            'categories' => LabelResource::collection($household->categories()->orderBy('name')->get()),
            'tags' => LabelResource::collection($household->tags()->orderBy('name')->get()),
            'fields' => FieldDefinitionResource::collection($fields),
            'values' => ItemFieldValue::query()
                ->whereIn('field_definition_id', $fields->modelKeys())
                ->get()
                ->map(fn (ItemFieldValue $value) => [
                    'item_id' => $value->item_id,
                    'field_id' => $value->field_definition_id,
                    'text' => $value->value_text,
                    'number' => $value->value_number,
                    'date' => $value->value_date?->format('Y-m-d'),
                    'boolean' => $value->value_bool,
                ]),
            'category_fields' => DB::table('category_field_definition')
                ->join('categories', 'categories.id', '=', 'category_field_definition.category_id')
                ->where('categories.household_id', $household->id)
                ->orderBy('categories.name')
                ->get(['categories.name as category', 'category_field_definition.field_definition_id as field_id']),
            'photos' => ItemPhotoResource::collection(
                ItemPhoto::query()
                    ->whereHas('item', fn ($query) => $query->where('household_id', $household->id))
                    ->orderBy('position')
                    ->orderBy('created_at')
                    ->get(),
            ),
        ]);
    }

    /**
     * Set label numbers aside for the person who asks. Their device gives
     * them to the things it creates, also while it has no connection.
     */
    public function reserveNumbers(Request $request, Household $household): JsonResponse
    {
        $count = $request->validate(['count' => ['required', 'integer', 'between:1,200']])['count'];

        return response()->json(['data' => $household->reserveNumbers($request->user(), (int) $count)], 201);
    }
}
