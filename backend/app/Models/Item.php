<?php

namespace App\Models;

use App\Models\Concerns\BelongsToHousehold;
use Illuminate\Database\Eloquent\Attributes\Scope;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * A thing in the inventory, with a stock that lies at one or more places.
 */
class Item extends Model implements BelongsToHousehold
{
    use HasUuids;

    protected $guarded = [];

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['hide_when_empty' => 'boolean'];
    }

    /**
     * The items the lists show: everything except used-up items that leave the lists.
     *
     * @param  Builder<$this>  $query
     */
    #[Scope]
    protected function listed(Builder $query): void
    {
        $query->where(fn (Builder $where) => $where
            ->where('hide_when_empty', false)
            ->orWhereHas('locations', fn (Builder $location) => $location->where('quantity', '>', 0)));
    }

    /**
     * The used-up items that left the lists.
     *
     * @param  Builder<$this>  $query
     */
    #[Scope]
    protected function usedUp(Builder $query): void
    {
        $query->where('hide_when_empty', true)
            ->whereDoesntHave('locations', fn (Builder $location) => $location->where('quantity', '>', 0));
    }

    public function householdId(): string
    {
        return $this->household_id;
    }

    /** @return BelongsTo<Household, $this> */
    public function household(): BelongsTo
    {
        return $this->belongsTo(Household::class);
    }

    /** @return HasMany<ItemLocation, $this> */
    public function locations(): HasMany
    {
        return $this->hasMany(ItemLocation::class)->orderBy('created_at')->orderBy('id');
    }

    /** @return HasMany<Removal, $this> */
    public function removals(): HasMany
    {
        return $this->hasMany(Removal::class);
    }

    /** @return HasMany<ItemPhoto, $this> */
    public function photos(): HasMany
    {
        return $this->hasMany(ItemPhoto::class)->orderBy('position')->orderBy('created_at');
    }

    /** @return HasMany<ItemFieldValue, $this> */
    public function fieldValues(): HasMany
    {
        return $this->hasMany(ItemFieldValue::class);
    }

    /** @return BelongsToMany<Category, $this> */
    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(Category::class);
    }

    /** @return BelongsToMany<Tag, $this> */
    public function tags(): BelongsToMany
    {
        return $this->belongsToMany(Tag::class);
    }
}
