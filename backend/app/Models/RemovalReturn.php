<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Pieces of a removal that came back, or were booked as gone instead.
 */
class RemovalReturn extends Model
{
    protected $guarded = [];

    public $timestamps = false;

    protected static function booted(): void
    {
        // Set here, not by the database, so the model knows its time right away.
        static::creating(fn (self $model) => $model->returned_at ??= now());
    }

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['written_off' => 'boolean', 'returned_at' => 'datetime'];
    }

    /** @return BelongsTo<Removal, $this> */
    public function removal(): BelongsTo
    {
        return $this->belongsTo(Removal::class);
    }
}
