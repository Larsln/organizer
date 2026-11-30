<?php

namespace App\Models;

use App\Models\Concerns\BelongsToHousehold;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * A box or other container that can be moved with its contents.
 */
class Box extends Model implements BelongsToHousehold
{
    use HasUuids;

    protected $guarded = [];

    public function householdId(): string
    {
        return $this->household_id;
    }

    /** @return BelongsTo<Household, $this> */
    public function household(): BelongsTo
    {
        return $this->belongsTo(Household::class);
    }

    /** @return BelongsTo<Cabinet, $this> */
    public function cabinet(): BelongsTo
    {
        return $this->belongsTo(Cabinet::class);
    }

    /** @return BelongsTo<Box, $this> */
    public function parent(): BelongsTo
    {
        return $this->belongsTo(self::class, 'parent_box_id');
    }

    /** @return HasMany<Box, $this> */
    public function children(): HasMany
    {
        return $this->hasMany(self::class, 'parent_box_id');
    }

    /** @return HasMany<ItemLocation, $this> */
    public function itemLocations(): HasMany
    {
        return $this->hasMany(ItemLocation::class);
    }

    /** @return BelongsToMany<Category, $this> */
    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(Category::class);
    }

    /** @return HasMany<BoxRemoval, $this> */
    public function removals(): HasMany
    {
        return $this->hasMany(BoxRemoval::class);
    }

    /**
     * The ids of this box and of every box that sits somewhere inside it.
     *
     * @return list<string>
     */
    public function selfAndDescendantIds(): array
    {
        $ids = [$this->id];
        $frontier = [$this->id];
        while ($frontier !== []) {
            $frontier = self::query()->whereIn('parent_box_id', $frontier)->pluck('id')->all();
            $ids = [...$ids, ...$frontier];
        }

        return $ids;
    }
}
