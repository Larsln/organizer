<?php

namespace App\Services\Auth;

/**
 * Verified claims of a person signed in at the OIDC provider.
 */
final readonly class OidcIdentity
{
    public function __construct(
        public string $subject,
        public ?string $email,
        public string $name,
    ) {}
}
