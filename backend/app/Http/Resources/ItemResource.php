<?php

namespace App\Http\Resources;

use App\Models\Item;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Item
 */
class ItemResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $first = $this->locations->first();

        return [
            'id' => $this->id,
            'household_id' => $this->household_id,
            'number' => $this->number,
            'title' => $this->title,
            'description' => $this->description,
            'external_barcode' => $this->external_barcode,
            'categories' => $this->categories->pluck('name')->sort()->values(),
            'tags' => $this->tags->pluck('name')->sort()->values(),
            // The stock: the sum of what lies at each of the item's places.
            'quantity' => (int) $this->locations->sum('quantity'),
            // The main place: the first one the item was put in.
            'cabinet_id' => $first?->box_id === null ? $first?->cabinet_id : null,
            'box_id' => $first?->box_id,
            // Whether the item leaves the lists once its last piece is gone.
            'hide_when_empty' => (bool) $this->hide_when_empty,
            // The pieces at the place the item is listed under; null outside such a list.
            'place_quantity' => $this->place_quantity,
        ];
    }
}
