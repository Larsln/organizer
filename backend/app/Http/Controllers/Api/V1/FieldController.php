<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\FieldKind;
use App\Http\Controllers\Controller;
use App\Http\Resources\FieldDefinitionResource;
use App\Http\Resources\ItemFieldValueResource;
use App\Models\FieldDefinition;
use App\Models\Household;
use App\Models\Item;
use App\Models\ItemFieldValue;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

/**
 * Free properties of items: the fields a household defined and the values items carry.
 */
class FieldController extends Controller
{
    public function index(Household $household): AnonymousResourceCollection
    {
        return FieldDefinitionResource::collection($household->fieldDefinitions()->orderBy('name')->get());
    }

    /**
     * Define a property. A name the household already uses returns that
     * property instead of a second one.
     */
    public function store(Request $request, Household $household): FieldDefinitionResource
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:100'],
            'kind' => ['required', Rule::enum(FieldKind::class)],
            'unit' => ['nullable', 'string', 'max:20'],
            'role' => ['nullable', Rule::in([FieldDefinition::ROLE_EXPIRY])],
        ]);
        $name = trim($data['name']);

        $field = $household->fieldDefinitions()->whereRaw('lower(name) = ?', [mb_strtolower($name)])->first()
            ?? $household->fieldDefinitions()->create([
                ...$this->chosen($request, 'field_definitions'),
                'name' => $name,
                'kind' => $data['kind'],
                'unit' => trim($data['unit'] ?? ''),
                'role' => $data['role'] ?? null,
            ]);

        return new FieldDefinitionResource($field);
    }

    /**
     * Ask for a property on every item of the named categories.
     */
    public function linkCategories(Request $request, FieldDefinition $field): Response
    {
        $data = $request->validate(['categories' => ['required', 'array'], 'categories.*' => ['string', 'max:100']]);

        $ids = $field->household->categories()->whereIn('name', $data['categories'])->pluck('id');
        foreach ($ids as $id) {
            $field->household->categories()->find($id)->fieldDefinitions()->syncWithoutDetaching([$field->id]);
        }

        return response()->noContent();
    }

    /**
     * The values of an item, and the properties its categories ask for.
     */
    public function values(Item $item): JsonResponse
    {
        $values = $item->fieldValues()->with('field')->get()->sortBy(fn (ItemFieldValue $value) => mb_strtolower($value->field->name));
        $wanted = FieldDefinition::query()
            ->whereIn('id', function ($query) use ($item) {
                $query->select('field_definition_id')->from('category_field_definition')
                    ->whereIn('category_id', $item->categories()->select('categories.id'));
            })
            ->orderBy('name')
            ->get();

        return response()->json([
            'values' => ItemFieldValueResource::collection($values->values()),
            'wanted' => FieldDefinitionResource::collection($wanted),
        ]);
    }

    /**
     * Set the value an item has for a property.
     *
     * @throws ValidationException
     */
    public function set(Request $request, Item $item, FieldDefinition $field): ItemFieldValueResource
    {
        abort_unless($field->household_id === $item->household_id, 404);

        $rule = match ($field->kind) {
            FieldKind::Text => ['required', 'string', 'max:2000'],
            FieldKind::Number => ['required', 'numeric'],
            FieldKind::Date => ['required', 'date_format:Y-m-d'],
            FieldKind::Boolean => ['required', 'boolean'],
        };
        $value = $request->validate(['value' => $rule])['value'];

        ItemFieldValue::query()->updateOrInsert(
            ['item_id' => $item->id, 'field_definition_id' => $field->id],
            [
                'value_text' => null, 'value_number' => null, 'value_date' => null, 'value_bool' => null,
                $field->kind->column() => $field->kind === FieldKind::Boolean ? $request->boolean('value') : $value,
                'updated_at' => now(),
            ],
        );

        return new ItemFieldValueResource(
            $item->fieldValues()->where('field_definition_id', $field->id)->with('field')->firstOrFail(),
        );
    }

    public function unset(Item $item, FieldDefinition $field): Response
    {
        $item->fieldValues()->where('field_definition_id', $field->id)->delete();

        return response()->noContent();
    }

    /**
     * Store a best-before date for an item. The household's expiry property
     * is defined on first use, under the name (and id) the client gives it.
     */
    public function bestBefore(Request $request, Item $item): Response
    {
        $data = $request->validate([
            'date' => ['required', 'date_format:Y-m-d'],
            'field_name' => ['required', 'string', 'max:100'],
            // The id the property gets when this request defines it.
            'field_id' => ['sometimes', 'uuid'],
        ]);

        $fields = $item->household->fieldDefinitions();
        $field = (clone $fields)->where('role', FieldDefinition::ROLE_EXPIRY)->first()
            ?? (clone $fields)->where('name', $data['field_name'])->first()
            ?? $fields->create([
                ...(isset($data['field_id']) ? ['id' => $data['field_id']] : []),
                'name' => $data['field_name'], 'kind' => FieldKind::Date, 'role' => FieldDefinition::ROLE_EXPIRY,
            ]);

        ItemFieldValue::query()->updateOrInsert(
            ['item_id' => $item->id, 'field_definition_id' => $field->id],
            ['value_text' => null, 'value_number' => null, 'value_bool' => null, 'value_date' => $data['date'], 'updated_at' => now()],
        );

        return response()->noContent();
    }

    /**
     * Items whose expiry date is past or within the next `days`, soonest first.
     */
    public function expiring(Request $request, Household $household): JsonResponse
    {
        $days = $request->validate(['days' => ['nullable', 'integer', 'between:0,3650']])['days'] ?? 30;

        $rows = ItemFieldValue::query()
            ->join('field_definitions', 'field_definitions.id', '=', 'item_field_values.field_definition_id')
            ->join('items', 'items.id', '=', 'item_field_values.item_id')
            ->where('field_definitions.household_id', $household->id)
            ->where('field_definitions.role', FieldDefinition::ROLE_EXPIRY)
            // Nothing is left of a used-up item that could expire.
            ->whereExists(fn ($stock) => $stock->from('item_locations')
                ->whereColumn('item_locations.item_id', 'items.id')
                ->where('item_locations.quantity', '>', 0))
            ->whereDate('value_date', '<=', today()->addDays((int) $days))
            ->orderBy('value_date')
            ->get(['items.id as item_id', 'items.title', 'value_date'])
            ->map(fn (ItemFieldValue $row) => [
                'item_id' => $row->item_id,
                'title' => $row->title,
                'date' => $row->value_date->format('Y-m-d'),
            ]);

        return response()->json(['data' => $rows]);
    }
}
