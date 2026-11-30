<?php

namespace App\Http\Resources;

use App\Models\Household;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Household
 */
class HouseholdResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            // What new items start with: leave the lists once they are used up.
            'hide_empty_items' => (bool) $this->hide_empty_items,
            // The role of the person who asks.
            'role' => $this->pivot?->role ?? $this->roleOf($request->user()),
        ];
    }
}
