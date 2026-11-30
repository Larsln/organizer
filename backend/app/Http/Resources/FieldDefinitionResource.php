<?php

namespace App\Http\Resources;

use App\Models\FieldDefinition;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin FieldDefinition
 */
class FieldDefinitionResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'household_id' => $this->household_id,
            'name' => $this->name,
            'kind' => $this->kind,
            'unit' => $this->unit,
            'role' => $this->role,
        ];
    }
}
