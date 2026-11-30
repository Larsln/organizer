<?php

namespace App\Models;

use App\Enums\FieldKind;
use App\Models\Concerns\BelongsToHousehold;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A property a household defined once, such as a volume or a best-before date.
 */
class FieldDefinition extends Model implements BelongsToHousehold
{
    use HasUuids;

    protected $guarded = [];

    public function householdId(): string
    {
        return $this->household_id;
    }

    public const ROLE_EXPIRY = 'expiry';

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['kind' => FieldKind::class];
    }

    /** @return BelongsTo<Household, $this> */
    public function household(): BelongsTo
    {
        return $this->belongsTo(Household::class);
    }
}
