<?php

namespace App\Http\Resources;

use App\Models\BoxRemoval;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin BoxRemoval
 */
class BoxRemovalResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'box_id' => $this->box_id,
            'box_title' => $this->box->title,
            'note' => $this->note,
            'removed_at' => $this->removed_at,
        ];
    }
}
