<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A whole box taken out of its place.
 */
class BoxRemoval extends Model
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
        return ['removed_at' => 'datetime', 'returned_at' => 'datetime'];
    }

    /** @return BelongsTo<Box, $this> */
    public function box(): BelongsTo
    {
        return $this->belongsTo(Box::class);
    }
}
