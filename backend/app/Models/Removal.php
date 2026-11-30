<?php

namespace App\Models;

use App\Enums\RemovalReason;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Pieces of an item taken out of their place: for a while, or for good.
 */
class Removal extends Model
{
    use HasUuids;

    protected $guarded = [];

    public $timestamps = false;

    protected static function booted(): void
    {
        // Set here, not by the database, so the model knows its time right away.
        static::creating(fn (self $model) => $model->removed_at ??= now());
    }

    /** @return array<string, string> */
    protected function casts(): array
    {
        return [
            'permanent' => 'boolean',
            'removed_at' => 'datetime',
            'reason' => RemovalReason::class,
        ];
    }

    /** @return BelongsTo<Item, $this> */
    public function item(): BelongsTo
    {
        return $this->belongsTo(Item::class);
    }

    /** @return BelongsTo<Cabinet, $this> */
    public function cabinet(): BelongsTo
    {
        return $this->belongsTo(Cabinet::class);
    }

    /** @return BelongsTo<Box, $this> */
    public function box(): BelongsTo
    {
        return $this->belongsTo(Box::class);
    }

    /** @return HasMany<RemovalReturn, $this> */
    public function returns(): HasMany
    {
        return $this->hasMany(RemovalReturn::class);
    }
}
