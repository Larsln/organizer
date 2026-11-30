<!doctype html>
<html lang="{{ app()->getLocale() }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex">
    <title>{{ __('auth.reset_title') }} · {{ config('app.name') }}</title>
    <style>
        :root { --paper: #FBF6EF; --surface: #FFFFFF; --line: #EFE4D7; --ink: #2B201B; --muted: #6B5D53; --accent: #1D6B7A; --on-accent: #FFFFFF; }
        @media (prefers-color-scheme: dark) {
            :root { --paper: #1C1613; --surface: #2A211C; --line: #3D312A; --ink: #F5ECE3; --muted: #C9BBAE; --accent: #4E9BA3; --on-accent: #071F24; }
        }
        body { margin: 0; padding: 48px 16px; background: var(--paper); color: var(--ink); font: 17px/1.5 -apple-system, system-ui, sans-serif; }
        main { max-width: 380px; margin: 0 auto; background: var(--surface); border: 1px solid var(--line); border-radius: 20px; padding: 24px; }
        h1 { margin: 0 0 16px; font-size: 22px; }
        p { margin: 0; color: var(--muted); }
        label { display: block; margin-bottom: 6px; font-size: 14px; font-weight: 600; color: var(--muted); }
        input { box-sizing: border-box; width: 100%; padding: 12px 14px; font: inherit; color: var(--ink); background: var(--paper); border: 1px solid var(--line); border-radius: 12px; }
        button { margin-top: 16px; width: 100%; padding: 14px; font: inherit; font-weight: 600; color: var(--on-accent); background: var(--accent); border: 0; border-radius: 14px; }
        .error { margin-top: 8px; font-size: 14px; color: #B3261E; }
    </style>
</head>
<body>
<main>
    <h1>{{ __('auth.reset_title') }}</h1>
    @if ($state === 'done')
        <p>{{ __('auth.reset_done') }}</p>
    @elseif ($state === 'invalid')
        <p>{{ __('auth.reset_invalid') }}</p>
    @else
        <form method="post" action="{{ url('reset-password') }}">
            <input type="hidden" name="token" value="{{ $token }}">
            <input type="hidden" name="email" value="{{ $email }}">
            <label for="password">{{ __('auth.reset_password') }}</label>
            <input id="password" name="password" type="password" autocomplete="new-password" minlength="8" required autofocus>
            @error('password') <div class="error">{{ $message }}</div> @enderror
            <button type="submit">{{ __('auth.reset_submit') }}</button>
        </form>
    @endif
</main>
</body>
</html>
