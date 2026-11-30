<?php

namespace App\Models;

use App\Models\Concerns\BelongsToHousehold;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * A household: the people who share one inventory.
 */
class Household extends Model implements BelongsToHousehold
{
    use HasUuids;

    protected $guarded = [];

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['hide_empty_items' => 'boolean'];
    }

    public function householdId(): string
    {
        return $this->id;
    }

    /**
     * @return BelongsToMany<User, $this>
     */
    public function users(): BelongsToMany
    {
        return $this->belongsToMany(User::class)->withPivot('role', 'joined_at');
    }

    /** @return HasMany<Cabinet, $this> */
    public function cabinets(): HasMany
    {
        return $this->hasMany(Cabinet::class);
    }

    /** @return HasMany<Box, $this> */
    public function boxes(): HasMany
    {
        return $this->hasMany(Box::class);
    }

    /** @return HasMany<Item, $this> */
    public function items(): HasMany
    {
        return $this->hasMany(Item::class);
    }

    /** @return HasMany<Category, $this> */
    public function categories(): HasMany
    {
        return $this->hasMany(Category::class);
    }

    /** @return HasMany<Tag, $this> */
    public function tags(): HasMany
    {
        return $this->hasMany(Tag::class);
    }

    /** @return HasMany<FieldDefinition, $this> */
    public function fieldDefinitions(): HasMany
    {
        return $this->hasMany(FieldDefinition::class);
    }

    /** @return HasMany<Invitation, $this> */
    public function invitations(): HasMany
    {
        return $this->hasMany(Invitation::class);
    }

    /**
     * The next number for a cabinet, box or item of this household.
     *
     * The row is locked while it counts, so two things created at the same
     * moment never share a number. Call it inside a transaction.
     */
    public function nextNumber(): int
    {
        $locked = self::query()->lockForUpdate()->findOrFail($this->id);
        $locked->increment('last_number');
        $this->last_number = $locked->last_number;

        return $locked->last_number;
    }

    /**
     * Sets numbers aside for a person, so their device can number new things
     * while it has no connection. Nobody else gets these numbers.
     *
     * @return array{first: int, last: int}
     */
    public function reserveNumbers(User $user, int $count): array
    {
        return DB::transaction(function () use ($user, $count) {
            $locked = self::query()->lockForUpdate()->findOrFail($this->id);
            $first = $locked->last_number + 1;
            $last = $locked->last_number + $count;
            $locked->update(['last_number' => $last]);
            $this->last_number = $last;
            DB::table('number_reservations')->insert([
                'household_id' => $this->id, 'user_id' => $user->id, 'first' => $first, 'last' => $last,
            ]);

            return ['first' => $first, 'last' => $last];
        });
    }

    /**
     * The number of a new cabinet, box or item: the next one, or the one a
     * device chose from the numbers its person reserved. Call it inside a
     * transaction.
     *
     * @throws ValidationException when the chosen number was not reserved or is in use
     */
    public function numberFor(User $user, ?int $chosen): int
    {
        if ($chosen === null) {
            return $this->nextNumber();
        }

        // Locked, so the same reserved number is not given to two things at once.
        self::query()->lockForUpdate()->findOrFail($this->id);
        $reserved = DB::table('number_reservations')
            ->where('household_id', $this->id)
            ->where('user_id', $user->id)
            ->where('first', '<=', $chosen)
            ->where('last', '>=', $chosen)
            ->exists();
        if (! $reserved) {
            throw ValidationException::withMessages(['number' => __('households.number_not_reserved')]);
        }
        foreach ([$this->cabinets(), $this->boxes(), $this->items()] as $things) {
            if ($things->where('number', $chosen)->exists()) {
                throw ValidationException::withMessages(['number' => __('households.number_taken')]);
            }
        }

        return $chosen;
    }

    public function roleOf(User $user): ?string
    {
        return $this->users()->whereKey($user->id)->first()?->pivot->role;
    }
}
