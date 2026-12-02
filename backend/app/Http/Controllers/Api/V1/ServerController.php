<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\Auth\OidcVerifier;
use Illuminate\Http\JsonResponse;

class ServerController extends Controller
{
    /**
     * Describe the server so clients can verify the URL and offer a sign-in.
     */
    public function __invoke(OidcVerifier $oidc): JsonResponse
    {
        return response()->json([
            'name' => config('app.name'),
            'supported_locales' => config('app.supported_locales'),
            'auth_methods' => array_keys(array_filter([
                'password' => config('services.password_login'),
                'oidc' => $oidc->isConfigured(),
            ])),
            'oidc' => $oidc->isConfigured() ? config('services.oidc') : null,
            'registration' => config('services.registration') && config('services.password_login'),
        ]);
    }
}
