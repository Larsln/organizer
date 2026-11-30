<?php

namespace App\Models\Concerns;

/**
 * Something that lives in one household. Requests that name it in the URL
 * are only served to members of that household.
 */
interface BelongsToHousehold
{
    public function householdId(): string;
}
