<?php

return [
    'failed' => 'Email address or password is wrong.',
    'failed_oidc' => 'The sign-in at the identity provider could not be verified.',
    'no_email_oidc' => 'The identity provider named no email address. Without one no account can be created.',
    'email_taken_oidc' => 'There is already an account for :email. An administrator can release it for the identity provider with "php artisan user:link-oidc :email".',
    'email_taken' => 'There is already an account for this email address.',
    'reset_title' => 'Set a new password',
    'reset_password' => 'New password',
    'reset_submit' => 'Save password',
    'reset_done' => 'Your password is changed. You can sign in with it in the app.',
    'reset_invalid' => 'This link has expired or was already used. Request a new one in the app.',
];
