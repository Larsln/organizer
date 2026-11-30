<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

/**
 * Carries out a change only once, however often it arrives.
 *
 * A device that works offline sends its changes later, and one that lost the
 * connection in the middle cannot tell whether a change went through. It
 * gives every change a key (`Idempotency-Key`) and simply sends it again; a
 * key that already went through is answered with 204 and changes nothing.
 *
 * The key is stored in the same transaction as the change, so there is no
 * moment in which one exists without the other.
 */
class HandleOnce
{
    public function handle(Request $request, Closure $next): Response
    {
        $key = $request->header('Idempotency-Key');
        if ($key === null || $request->isMethodSafe() || $request->user() === null) {
            return $next($request);
        }
        abort_if($key === '' || strlen($key) > 64, 422);

        DB::beginTransaction();
        try {
            // Waits here while the same key is still being handled elsewhere.
            $isNew = DB::table('handled_requests')->insertOrIgnore(['user_id' => $request->user()->id, 'key' => $key]) === 1;
            if (! $isNew) {
                DB::rollBack();

                return response()->noContent()->header('Idempotent-Replay', 'true');
            }

            $response = $next($request);
            $response->isSuccessful() ? DB::commit() : DB::rollBack();

            return $response;
        } catch (Throwable $error) {
            DB::rollBack();
            throw $error;
        }
    }
}
