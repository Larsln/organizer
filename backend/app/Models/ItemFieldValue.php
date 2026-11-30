<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * The value one item has for one property.
 */
class ItemFieldValue extends Model
{
    protected $guarded = [];

    public $incrementing = false;

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['value_number' => 'float', 'value_date' => 'date:Y-m-d', 'value_bool' => 'boolean'];
    }

    /** @return BelongsTo<FieldDefinition, $this> */
    public function field(): BelongsTo
    {
        return $this->belongsTo(FieldDefinition::class, 'field_definition_id');
    }
}
