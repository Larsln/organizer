<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class RevokeUserTokens extends Command
{
    protected $signature = 'user:revoke {email : The account whose devices are signed out}';

    protected $description = 'Sign a person out on every device';

    /**
     * Removing someone at the identity provider does not reach devices
     * that are signed in already; this command does.
     */
    public function handle(): int
    {
        $email = Str::lower($this->argument('email'));
        $user = User::firstWhere('email', $email);

        if ($user === null) {
            $this->error("There is no account {$email}.");

            return self::FAILURE;
        }

        $count = $user->tokens()->delete();
        $this->info("Signed {$email} out on {$count} device(s).");

        return self::SUCCESS;
    }
}
