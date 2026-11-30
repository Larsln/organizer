<?php

namespace App\Http\Middleware;

use App\Models\Concerns\BelongsToHousehold;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Serves a request only when the signed-in person belongs to the household
 * of everything the URL names.
 *
 * A stranger gets the same answer as for something that does not exist, so
 * ids of other households cannot be probed.
 */
class EnsureHouseholdMember
{
    public function handle(Request $request, Closure $next): Response
    {
        $households = [];
        foreach ($request->route()->parameters() as $parameter) {
            if ($parameter instanceof BelongsToHousehold) {
                $households[$parameter->householdId()] = true;
            }
        }

        if ($households !== []) {
            $member = $request->user()->households()->whereKey(array_keys($households))->count();
            abort_unless($member === count($households), 404);
        }

        return $next($request);
    }
}
