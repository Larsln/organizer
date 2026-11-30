<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

use function Laravel\Prompts\password;

class CreateUser extends Command
{
    protected $signature = 'user:create {email : The address the person signs in with}
        {--name= : The name shown to other members}
        {--password= : The password; asked for when left out}';

    protected $description = 'Create an account, or set a new password for an existing one';

    public function handle(): int
    {
        $email = Str::lower($this->argument('email'));
        $password = $this->option('password') ?? password('Password', required: true);

        if (mb_strlen($password) < 8) {
            $this->error('The password needs at least 8 characters.');

            return self::FAILURE;
        }

        $user = User::firstWhere('email', $email);
        if ($user !== null) {
            $user->update(['password' => $password]);
            $user->tokens()->delete();
            $this->info("New password set for {$email}. All devices are signed out.");

            return self::SUCCESS;
        }

        User::create([
            'email' => $email,
            'name' => $this->option('name') ?? Str::before($email, '@'),
            'password' => $password,
        ]);
        $this->info("Account {$email} created.");

        return self::SUCCESS;
    }
}
