<?php

namespace Tests;

use App\Models\Household;
use App\Models\User;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Laravel\Sanctum\Sanctum;

abstract class TestCase extends BaseTestCase
{
    /**
     * Refuse to run against anything but a test database. Tests reset the
     * database, which must never hit the data of a running installation.
     */
    protected function setUp(): void
    {
        parent::setUp();

        if (! str_ends_with((string) config('database.connections.pgsql.database'), '_test')) {
            $this->fail('Tests must run against a database whose name ends in "_test".');
        }
    }

    /**
     * Signs a new person in and gives them a household they own.
     */
    protected function signInWithHousehold(string $name = 'Zuhause'): Household
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        return $this->householdOf($user, $name);
    }

    protected function householdOf(User $user, string $name = 'Zuhause', string $role = 'owner'): Household
    {
        $household = Household::create(['name' => $name]);
        $household->users()->attach($user, ['role' => $role]);

        return $household;
    }

    /**
     * Creates something through the API and returns its data.
     *
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    protected function create(Household $household, string $what, array $payload): array
    {
        return $this->postJson("/api/v1/households/{$household->id}/{$what}", $payload)
            ->assertCreated()
            ->json('data');
    }
}
