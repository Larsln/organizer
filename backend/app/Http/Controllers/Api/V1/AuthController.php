<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\User;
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
        $data = $request->validate([
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);

        $user = User::firstWhere('email', Str::lower($data['email']));

        if ($user === null || ! Hash::check($data['password'], $user->password)) {
            throw ValidationException::withMessages(['email' => __('auth.failed')]);
        }

        return $this->tokenResponse($user, $data['device_name']);
    }

    /**
     * Create an account and sign it in.
     *
     * @throws ValidationException
     */
    public function register(Request $request): JsonResponse
    {
        abort_unless(config('services.registration'), 404);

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
