<?php

namespace App\Models;

use App\Models\Concerns\BelongsToHousehold;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A photo of an item, stored on the private disk.
 */
class ItemPhoto extends Model implements BelongsToHousehold
{
    use HasUuids;

    protected $guarded = [];

    public function householdId(): string
    {
        return $this->item->household_id;
    }

    /** @return BelongsTo<Item, $this> */
    public function item(): BelongsTo
    {
        return $this->belongsTo(Item::class);
    }
}
