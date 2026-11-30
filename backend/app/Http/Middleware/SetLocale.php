<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Answers in the language the client asks for, when the server speaks it.
 */
class SetLocale
{
    public function handle(Request $request, Closure $next): Response
    {
        $locale = $request->getPreferredLanguage(config('app.supported_locales'));
        if ($locale !== null) {
            app()->setLocale($locale);
        }

        return $next($request);
    }
}
