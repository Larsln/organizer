<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Contracts\View\View;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password as PasswordRule;

/**
 * The page a password-reset mail links to.
 */
class PasswordResetController extends Controller
{
    public function show(Request $request, string $token): View
    {
        return view('reset-password', ['token' => $token, 'email' => (string) $request->query('email'), 'state' => 'form']);
    }

    /**
     * Set the new password and sign every device out.
     */
    public function update(Request $request): View
    {
        $data = $request->validate([
            'token' => ['required', 'string'],
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string', PasswordRule::min(8)],
        ]);

        $status = Password::reset(
            [...$data, 'email' => Str::lower($data['email'])],
            function (User $user, string $password) {
                $user->forceFill(['password' => $password])->save();
                $user->tokens()->delete();
            },
        );

        return view('reset-password', [
            'token' => $data['token'],
            'email' => $data['email'],
            'state' => $status === Password::PASSWORD_RESET ? 'done' : 'invalid',
        ]);
    }
}
