<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Services\Auth\InvalidIdTokenException;
use App\Services\Auth\OidcIdentity;
use App\Services\Auth\OidcVerifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password as PasswordRule;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /**
     * Exchange email and password for an API token.
     *
     * @throws ValidationException
     */
    public function login(Request $request): JsonResponse
    {
        abort_unless(config('services.password_login'), 404);

        $data = $request->validate([
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);

        $user = User::firstWhere('email', Str::lower($data['email']));

        if ($user?->password === null || ! Hash::check($data['password'], $user->password)) {
            throw ValidationException::withMessages(['email' => __('auth.failed')]);
        }

        return $this->tokenResponse($user, $data['device_name']);
    }

    /**
     * Exchange an ID token of the configured OIDC provider for an API token.
     *
     * The account is found by its subject. On first sign-in it takes over the
     * local account with the same email address if an administrator released
     * it with `user:link-oidc`, and is created otherwise. An address that a
     * local account already uses is refused, so nobody signs in as someone
     * else by choosing their address at the provider.
     *
     * @throws ValidationException
     */
    public function oidc(Request $request, OidcVerifier $verifier): JsonResponse
    {
        abort_unless($verifier->isConfigured(), 404);

        $data = $request->validate([
            'id_token' => ['required', 'string'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);

        try {
            $identity = $verifier->verify($data['id_token']);
        } catch (InvalidIdTokenException) {
            throw ValidationException::withMessages(['id_token' => __('auth.failed_oidc')]);
        }

        $user = User::firstWhere('oidc_sub', $identity->subject) ?? $this->firstOidcSignIn($identity);

        // The address follows the provider, unless someone else has it here.
        $email = $identity->email !== null && ! User::where('email', $identity->email)->whereKeyNot($user->id)->exists()
            ? $identity->email
            : $user->email;

        $user->fill([
            'oidc_sub' => $identity->subject,
            'oidc_link_allowed' => false,
            'name' => $identity->name,
            'email' => $email,
        ])->save();

        return $this->tokenResponse($user, $data['device_name']);
    }

    /**
     * The account of someone the provider vouches for the first time: the
     * local one released for them, or a new one if their address is free.
     *
     * @throws ValidationException
     */
    private function firstOidcSignIn(OidcIdentity $identity): User
    {
        if ($identity->email === null) {
            throw ValidationException::withMessages(['id_token' => __('auth.no_email_oidc')]);
        }

        $local = User::firstWhere('email', $identity->email);

        if ($local === null) {
            return new User;
        }
        if ($local->oidc_sub !== null || ! $local->oidc_link_allowed) {
            throw ValidationException::withMessages(['id_token' => __('auth.email_taken_oidc', ['email' => $identity->email])]);
        }

        return $local;
    }

    /**
     * Create an account and sign it in.
     *
     * @throws ValidationException
     */
    public function register(Request $request): JsonResponse
    {
        abort_unless(config('services.registration') && config('services.password_login'), 404);

        $data = $request->validate([
            'email' => ['required', 'string', 'email', 'max:255'],
            'password' => ['required', 'string', PasswordRule::min(8)],
            'name' => ['nullable', 'string', 'max:100'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);
        $email = Str::lower($data['email']);

        if (User::where('email', $email)->exists()) {
            throw ValidationException::withMessages(['email' => __('auth.email_taken')]);
        }

        $user = User::create([
            'email' => $email,
            'name' => $data['name'] ?? Str::before($email, '@'),
            'password' => $data['password'],
        ]);

        return $this->tokenResponse($user, $data['device_name'])->setStatusCode(201);
    }

    /**
     * Send a link to set a new password.
     *
     * Answers the same whether or not the address has an account, so nobody
     * learns from this who uses the server.
     */
    public function forgotPassword(Request $request): Response
    {
        abort_unless(config('services.password_login'), 404);

        $data = $request->validate(['email' => ['required', 'string', 'email']]);

        Password::sendResetLink(['email' => Str::lower($data['email'])]);

        return response()->noContent();
    }

    private function tokenResponse(User $user, string $deviceName): JsonResponse
    {
        return response()->json([
            'token' => $user->createToken($deviceName)->plainTextToken,
            'user' => new UserResource($user),
        ]);
    }

    /**
     * Revoke the token the request was made with.
     */
    public function logout(Request $request): Response
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }

    /**
     * Show the signed-in user.
     */
    public function user(Request $request): UserResource
    {
        return new UserResource($request->user());
    }
}
