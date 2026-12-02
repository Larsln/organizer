<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class LinkOidcUser extends Command
{
    protected $signature = 'user:link-oidc {email : The local account the provider account may take over}';

    protected $description = 'Let the next identity provider sign-in with the same email address take over a local account';

    /**
     * An account that is linked already is released again, for example
     * after the provider was set up anew and issues other subjects.
     */
    public function handle(): int
    {
        $email = Str::lower($this->argument('email'));
        $user = User::firstWhere('email', $email);

        if ($user === null) {
            $this->error("There is no account {$email}.");

            return self::FAILURE;
        }

        $user->update(['oidc_sub' => null, 'oidc_link_allowed' => true]);
        $this->info("The next sign-in of {$email} at the identity provider takes over this account.");

        return self::SUCCESS;
    }
}
