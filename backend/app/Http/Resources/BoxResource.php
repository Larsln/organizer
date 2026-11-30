<?php

namespace App\Http\Resources;

use App\Models\Box;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Box
 */
class BoxResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'household_id' => $this->household_id,
            'number' => $this->number,
            'title' => $this->title,
            'description' => $this->description,
            'cabinet_id' => $this->cabinet_id,
            'parent_box_id' => $this->parent_box_id,
            'categories' => $this->categories->pluck('name')->sort()->values(),
        ];
    }
}
