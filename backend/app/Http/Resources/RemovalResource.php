<?php

namespace App\Http\Resources;

use App\Models\Removal;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Removal
 */
class RemovalResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'item_id' => $this->item_id,
            'item_title' => $this->item->title,
            // The stock of the item, so a list can say "2 of 5 are out".
            'item_quantity' => (int) $this->item->locations->sum('quantity'),
            'household_id' => $this->item->household_id,
            'quantity_out' => $this->out,
            'note' => $this->note,
            'removed_at' => $this->removed_at,
            'from_cabinet_id' => $this->box_id === null ? $this->cabinet_id : null,
            'from_box_id' => $this->box_id,
            'from_cabinet_title' => $this->box_id === null ? $this->cabinet?->title : null,
            'from_box_title' => $this->box?->title,
        ];
    }
}
