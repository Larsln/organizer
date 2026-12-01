<?php

namespace Tests\Feature\Api;

use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class AuthApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_describes_the_server_without_authentication(): void
    {
        $this->getJson('/api/v1/server')
            ->assertOk()
            ->assertJsonPath('name', config('app.name'))
            ->assertJsonPath('auth_methods', ['password'])
            ->assertJsonPath('registration', true);
    }

    public function test_it_issues_a_token_that_grants_access(): void
    {
        User::factory()->create(['email' => 'lars@example.com', 'password' => 'correct-horse']);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'Lars@Example.com',
            'password' => 'correct-horse',
            'device_name' => 'iPhone',
        ])->assertOk()->assertJsonPath('user.email', 'lars@example.com')->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/user')
            ->assertOk()
            ->assertJsonPath('data.email', 'lars@example.com')
            ->assertJsonMissingPath('data.password');
    }

    public function test_it_rejects_wrong_credentials_and_missing_tokens(): void
    {
        User::factory()->create(['email' => 'lars@example.com', 'password' => 'correct-horse']);

        $this->postJson('/api/v1/auth/login', ['email' => 'lars@example.com', 'password' => 'wrong', 'device_name' => 'iPhone'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email');
        $this->postJson('/api/v1/auth/login', ['email' => 'nobody@example.com', 'password' => 'wrong', 'device_name' => 'iPhone'])
            ->assertUnprocessable();
        $this->getJson('/api/v1/households')->assertUnauthorized();
    }

    public function test_a_person_can_register_and_is_signed_in(): void
    {
        $token = $this->postJson('/api/v1/auth/register', [
            'email' => 'New@Example.com',
            'password' => 'long-enough',
            'device_name' => 'iPhone',
        ])->assertCreated()->assertJsonPath('user.name', 'new')->json('token');

        $this->withToken($token)->getJson('/api/v1/households')->assertOk()->assertJsonCount(0, 'data');

        $this->postJson('/api/v1/auth/register', ['email' => 'new@example.com', 'password' => 'long-enough', 'device_name' => 'iPad'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email');
        $this->postJson('/api/v1/auth/register', ['email' => 'other@example.com', 'password' => 'short', 'device_name' => 'iPad'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('password');
    }

    public function test_registration_can_be_turned_off(): void
    {
        config(['services.registration' => false]);

        $this->getJson('/api/v1/server')->assertJsonPath('registration', false);
        $this->postJson('/api/v1/auth/register', ['email' => 'new@example.com', 'password' => 'long-enough', 'device_name' => 'iPhone'])
            ->assertNotFound();
    }

    public function test_logging_out_revokes_the_token(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('iPhone')->plainTextToken;

        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertNoContent();

        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_a_forgotten_password_is_reset_through_the_mailed_link(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'lars@example.com', 'password' => 'old-password']);
        $user->createToken('iPhone');

        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'lars@example.com'])->assertNoContent();
        // An unknown address gets the same answer.
        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'nobody@example.com'])->assertNoContent();

        $token = null;
        Notification::assertSentTo($user, ResetPassword::class, function (ResetPassword $mail) use (&$token) {
            $token = $mail->token;

            return true;
        });

        $this->get("/reset-password/{$token}?email=lars@example.com")->assertOk()->assertSee('name="password"', false);
        $this->post('/reset-password', ['token' => 'wrong', 'email' => 'lars@example.com', 'password' => 'brand-new-password'])
            ->assertOk()->assertSee(__('auth.reset_invalid'));
        $this->post('/reset-password', ['token' => $token, 'email' => 'lars@example.com', 'password' => 'brand-new-password'])
            ->assertOk()->assertSee(__('auth.reset_done'));

        $this->assertSame(0, $user->tokens()->count());
        $this->postJson('/api/v1/auth/login', ['email' => 'lars@example.com', 'password' => 'brand-new-password', 'device_name' => 'iPhone'])
            ->assertOk();
    }
}
