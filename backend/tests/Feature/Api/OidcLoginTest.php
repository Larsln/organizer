<?php

namespace Tests\Feature\Api;

use App\Models\User;
use App\Services\Auth\OidcVerifier;
use Firebase\JWT\JWT;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Http;
use Illuminate\Testing\TestResponse;
use OpenSSLAsymmetricKey;
use Tests\TestCase;

class OidcLoginTest extends TestCase
{
    use RefreshDatabase;

    private const string ISSUER = 'https://idp.test/application/o/putaway/';

    private const string CLIENT_ID = 'putaway-client';

    private OpenSSLAsymmetricKey $key;

    protected function setUp(): void
    {
        parent::setUp();

        $this->key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        $details = openssl_pkey_get_details($this->key)['rsa'];

        config(['services.oidc' => ['issuer' => self::ISSUER, 'client_id' => self::CLIENT_ID]]);
        Http::preventStrayRequests();
        Http::fake([
            'idp.test/application/o/putaway/.well-known/openid-configuration' => Http::response([
                'issuer' => self::ISSUER,
                'jwks_uri' => 'https://idp.test/jwks',
            ]),
            'idp.test/jwks' => Http::response(['keys' => [[
                'kty' => 'RSA',
                'kid' => 'key-1',
                'use' => 'sig',
                'alg' => 'RS256',
                'n' => $this->base64Url($details['n']),
                'e' => $this->base64Url($details['e']),
            ]]]),
        ]);
    }

    public function test_the_server_advertises_the_provider(): void
    {
        $this->getJson('/api/v1/server')
            ->assertJsonPath('auth_methods', ['password', 'oidc'])
            ->assertJsonPath('oidc.issuer', self::ISSUER)
            ->assertJsonPath('oidc.client_id', self::CLIENT_ID);
    }

    public function test_a_valid_token_creates_the_account_and_signs_in(): void
    {
        $token = $this->login($this->idToken())->assertOk()->assertJsonPath('user.email', 'lars@example.com')->json('token');

        $this->withToken($token)->getJson('/api/v1/auth/user')->assertJsonPath('data.name', 'Lars');
        $this->withToken($token)->getJson('/api/v1/households')->assertOk();
        $this->login($this->idToken(['name' => 'Lars L.']))->assertOk();

        $this->assertSame('Lars L.', User::sole()->name);
        $this->assertSame('subject-1', User::sole()->oidc_sub);
        $this->assertNull(User::sole()->password);
    }

    public function test_an_account_without_a_password_cannot_sign_in_with_one(): void
    {
        $this->login($this->idToken())->assertOk();

        $this->postJson('/api/v1/auth/login', ['email' => 'lars@example.com', 'password' => '', 'device_name' => 'iPhone'])
            ->assertUnprocessable();
        $this->postJson('/api/v1/auth/login', ['email' => 'lars@example.com', 'password' => 'anything', 'device_name' => 'iPhone'])
            ->assertUnprocessable();
    }

    public function test_a_local_account_with_the_same_address_is_not_taken_over(): void
    {
        $local = User::factory()->create(['email' => 'lars@example.com']);

        $this->login($this->idToken(['email' => 'Lars@Example.com']))->assertUnprocessable()->assertJsonValidationErrors('id_token');

        $this->assertNull($local->refresh()->oidc_sub);
        $this->assertSame(1, User::count());
    }

    public function test_a_released_local_account_is_taken_over_once(): void
    {
        $local = User::factory()->create(['email' => 'lars@example.com']);

        $this->artisan('user:link-oidc', ['email' => 'Lars@example.com'])->assertSuccessful();
        $this->login($this->idToken())->assertOk()->assertJsonPath('user.id', $local->id);

        $this->assertSame('subject-1', $local->refresh()->oidc_sub);
        $this->assertFalse($local->oidc_link_allowed);
        $this->login($this->idToken(['sub' => 'subject-2']))->assertUnprocessable();
    }

    public function test_a_linked_account_can_be_released_for_a_new_subject(): void
    {
        $user = User::factory()->create(['email' => 'lars@example.com', 'oidc_sub' => 'old-subject']);

        $this->artisan('user:link-oidc', ['email' => 'lars@example.com'])->assertSuccessful();
        $this->login($this->idToken())->assertOk()->assertJsonPath('user.id', $user->id);

        $this->assertSame('subject-1', $user->refresh()->oidc_sub);
    }

    public function test_the_address_follows_the_provider_unless_someone_else_has_it(): void
    {
        $this->login($this->idToken())->assertOk();
        $this->login($this->idToken(['email' => 'new@example.com']))->assertOk()->assertJsonPath('user.email', 'new@example.com');

        User::factory()->create(['email' => 'taken@example.com']);
        $this->login($this->idToken(['email' => 'taken@example.com']))->assertOk()->assertJsonPath('user.email', 'new@example.com');
        $this->login($this->idToken(['email' => null]))->assertOk()->assertJsonPath('user.email', 'new@example.com');
    }

    public function test_a_first_sign_in_needs_an_address(): void
    {
        $this->login($this->idToken(['email' => null]))->assertUnprocessable()->assertJsonValidationErrors('id_token');

        $this->assertSame(0, User::count());
    }

    public function test_revoking_signs_a_person_out_on_every_device(): void
    {
        $user = User::factory()->create(['email' => 'lars@example.com']);
        $phone = $user->createToken('phone')->plainTextToken;
        $user->createToken('tablet');
        $other = User::factory()->create()->createToken('phone')->plainTextToken;

        $this->artisan('user:revoke', ['email' => 'lars@example.com'])->assertSuccessful();

        $this->assertSame(0, $user->tokens()->count());
        $this->withToken($phone)->getJson('/api/v1/auth/user')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($other)->getJson('/api/v1/auth/user')->assertOk();
    }

    public function test_the_user_commands_name_unknown_accounts(): void
    {
        $this->artisan('user:link-oidc', ['email' => 'nobody@example.com'])->assertFailed();
        $this->artisan('user:revoke', ['email' => 'nobody@example.com'])->assertFailed();
    }

    public function test_it_rejects_tokens_it_cannot_trust(): void
    {
        $foreignKey = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);

        $this->login($this->idToken(['aud' => 'another-client']))->assertUnprocessable();
        $this->login($this->idToken(['iss' => 'https://evil.test/']))->assertUnprocessable();
        $this->login($this->idToken(['exp' => time() - 60]))->assertUnprocessable();
        $this->login($this->idToken(key: $foreignKey))->assertUnprocessable();
        $this->login('not-a-token')->assertUnprocessable();

        $this->assertSame(0, User::count());
    }

    public function test_the_endpoint_does_not_exist_without_a_provider(): void
    {
        config(['services.oidc' => ['issuer' => null, 'client_id' => null]]);
        $this->app->forgetInstance(OidcVerifier::class);

        $this->login($this->idToken())->assertNotFound();
        $this->getJson('/api/v1/server')->assertJsonPath('auth_methods', ['password'])->assertJsonPath('oidc', null);
    }

    public function test_passwords_can_be_turned_off(): void
    {
        config(['services.password_login' => false]);
        User::factory()->create(['email' => 'local@example.com', 'password' => 'correct-horse']);

        $this->getJson('/api/v1/server')->assertJsonPath('auth_methods', ['oidc'])->assertJsonPath('registration', false);
        $this->postJson('/api/v1/auth/login', ['email' => 'local@example.com', 'password' => 'correct-horse', 'device_name' => 'iPhone'])
            ->assertNotFound();
        $this->postJson('/api/v1/auth/register', ['email' => 'new@example.com', 'password' => 'long-enough', 'device_name' => 'iPhone'])
            ->assertNotFound();
        $this->postJson('/api/v1/auth/forgot-password', ['email' => 'local@example.com'])->assertNotFound();
        $this->login($this->idToken())->assertOk();
    }

    /**
     * @return TestResponse<JsonResponse>
     */
    private function login(string $idToken): TestResponse
    {
        return $this->postJson('/api/v1/auth/oidc', ['id_token' => $idToken, 'device_name' => 'iPhone']);
    }

    /**
     * @param  array<string, mixed>  $claims
     */
    private function idToken(array $claims = [], ?OpenSSLAsymmetricKey $key = null): string
    {
        return JWT::encode([
            'iss' => self::ISSUER,
            'aud' => self::CLIENT_ID,
            'sub' => 'subject-1',
            'exp' => time() + 300,
            'preferred_username' => 'lars',
            'name' => 'Lars',
            'email' => 'lars@example.com',
            ...$claims,
        ], $key ?? $this->key, 'RS256', 'key-1');
    }

    private function base64Url(string $bytes): string
    {
        return rtrim(strtr(base64_encode($bytes), '+/', '-_'), '=');
    }
}
