<?php

return [
    'failed' => 'E-Mail-Adresse oder Passwort stimmen nicht.',
    'failed_oidc' => 'Die Anmeldung beim Identity-Provider konnte nicht bestätigt werden.',
    'no_email_oidc' => 'Der Identity-Provider hat keine E-Mail-Adresse genannt. Ohne sie kann kein Konto angelegt werden.',
    'email_taken_oidc' => 'Für :email gibt es schon ein Konto. Eine Administratorin oder ein Administrator kann es mit "php artisan user:link-oidc :email" für den Identity-Provider freigeben.',
    'email_taken' => 'Für diese E-Mail-Adresse gibt es schon ein Konto.',
    'reset_title' => 'Neues Passwort festlegen',
    'reset_password' => 'Neues Passwort',
    'reset_submit' => 'Passwort speichern',
    'reset_done' => 'Dein Passwort ist geändert. Du kannst dich in der App damit anmelden.',
    'reset_invalid' => 'Dieser Link ist abgelaufen oder wurde schon benutzt. Fordere in der App einen neuen an.',
];
