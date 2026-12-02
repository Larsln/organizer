<?php

namespace App\Providers;

use App\Services\Auth\OidcVerifier;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->singleton(OidcVerifier::class, fn () => new OidcVerifier(
            config('services.oidc.issuer'),
            config('services.oidc.client_id'),
        ));
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        //
    }
}
