<?php

namespace App\Http\Resources;

use App\Models\ItemFieldValue;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin ItemFieldValue
 */
class ItemFieldValueResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'field' => new FieldDefinitionResource($this->field),
            'text' => $this->value_text,
            'number' => $this->value_number,
            'date' => $this->value_date?->format('Y-m-d'),
            'boolean' => $this->value_bool,
        ];
    }
}
