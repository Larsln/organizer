<?php

namespace App\Http\Resources;

use App\Models\ItemLocation;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin ItemLocation
 */
class ItemLocationResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'item_id' => $this->item_id,
            'quantity' => $this->quantity,
            'cabinet_id' => $this->box_id === null ? $this->cabinet_id : null,
            'box_id' => $this->box_id,
            'place_title' => $this->box?->title ?? $this->cabinet?->title,
            'place_number' => $this->box?->number ?? $this->cabinet?->number,
        ];
    }
}
