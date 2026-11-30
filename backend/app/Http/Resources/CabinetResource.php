<?php

namespace App\Http\Resources;

use App\Models\Cabinet;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Cabinet
 */
class CabinetResource extends JsonResource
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
            'location' => $this->location,
            'categories' => $this->categories->pluck('name')->sort()->values(),
        ];
    }
}
