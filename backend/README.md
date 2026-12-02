# Putaway backend

The server of Putaway (working name: Organizer), a household inventory: cabinets, boxes and items with
labels, stock, things that are out, free properties and photos. It is a
Laravel application with a JSON API; the native iOS app in `../native` is its
client.

Every household runs on a server of its choice. There is no central service.

- **API**: [docs/api.md](docs/api.md)
- **Stack**: Laravel 13, PHP 8.5 on FrankenPHP, PostgreSQL 17, Sanctum tokens

## Development

You need Docker with the Compose plugin.

```sh
cp .env.example .env
docker compose -p organizer-backend up -d --build
./artisan.sh composer install
./artisan.sh php artisan key:generate
./artisan.sh php artisan migrate
```

The server answers on <http://localhost:8300>. `./artisan.sh` runs a command
inside the app container:

```sh
./artisan.sh php artisan test          # tests, against the database organizer_test
./artisan.sh vendor/bin/pint           # code style
./artisan.sh php artisan user:create someone@example.org
```

## Running your own server

You need a machine with Docker and its Compose plugin that is always on: a
home server, a NAS or a rented one.

1. Get this directory onto it and run the set-up with the address the app
   will reach the server under:

   ```sh
   git clone https://github.com/Larsln/organizer.git
   cd organizer/backend
   ./setup.sh https://putaway.example.org
   ```

   It writes `.env` with a fresh key and database password, builds the image
   and starts the server on port 8300 (`PORT=8080 ./setup.sh …` for another
   one). The database is migrated on every start.
2. Make the server reachable under that address. Inside the home network the
   app accepts plain `http://<address of the machine>:8300`. From outside,
   iOS only talks to it over HTTPS with a valid certificate: put a reverse
   proxy with TLS in front of the port.
3. Open the app. It asks for the address first, then people create their
   account there.

The commands below are meant to be run in this directory, with
`-f compose.production.yaml` after `docker compose`, or after renaming that
file to `compose.yaml`.

Set `REGISTRATION_ENABLED=false` in `.env` once everyone has an account and
start again with `docker compose up -d`; after that an administrator adds
people with

```sh
docker compose exec app php artisan user:create someone@example.org
```

To update, fetch the new version and run `docker compose up -d --build`.
What needs a backup: `.env`, and the volumes `db-data` (the database) and
`storage` (the photos).

The same command sets a new password for an existing account. "Forgot
password" in the app needs a working `MAIL_*` configuration.

### Signing in with Authentik or another OpenID Connect provider

People can sign in at an identity provider instead of, or next to, an account
with a password. With Authentik:

1. *Applications → Providers → Create → OAuth2/OpenID Provider*. Client type
   **Public** (the app uses PKCE, there is no client secret), redirect URI
   `putaway://oidc` (strict), and a **signing key** selected: without one
   Authentik signs with HS256 and the server, which expects RS256, refuses the
   token. Scopes `openid`, `profile`, `email`.
2. *Applications → Applications → Create* with that provider. Bind a group to
   it, otherwise every account of your Authentik may sign in.
3. Put the issuer, exactly as the provider shows it under *OpenID
   Configuration Issuer*, and the client id into `.env` and start again with
   `docker compose up -d`:

   ```sh
   OIDC_ISSUER=https://auth.example.org/application/o/putaway/
   OIDC_CLIENT_ID=…
   ```

`/api/v1/server` then lists `"auth_methods":["password","oidc"]` and the app
shows *Sign in with single sign-on*. `PASSWORD_LOGIN=false` leaves only that
way in: nobody signs in, registers or resets a password locally any more.

The account belongs to the email address the provider names; the name follows
the provider on every sign-in. A first sign-in creates the account. If a local
account already uses the address, the sign-in is refused, so that nobody
becomes someone else by choosing their address at the provider. An
administrator releases such an account once:

```sh
docker compose exec app php artisan user:link-oidc someone@example.org
```

The next sign-in at the provider with that address takes it over, with its
households; from then on only the provider's id counts. Removing someone at
the provider does not reach devices that are signed in already:

```sh
docker compose exec app php artisan user:revoke someone@example.org
```

## Moving over from the Supabase version

`scripts/export-supabase.sql` writes everything the old version stored as one
JSON document and `organizer:import` reads it. Ids and label numbers stay the
same, so printed labels keep working, and people keep their password. Pipe one
into the other so the document, which contains the password hashes, never
lies on disk:

```sh
docker exec -i supabase-db psql -U postgres -d postgres -q -f - < scripts/export-supabase.sql \
  | docker compose exec -T app php artisan organizer:import -
```

Photos are files in Supabase storage; copy the bucket's folder next to the
server and pass it with `--photos=<folder>`. The import refuses to run twice
for the same household and changes nothing in the old database.

## How it is built

- `app/Services/Stock` holds every change to stock and places. Each operation
  is one database transaction: `StockKeeper` creates, moves, takes out and
  puts back; `OutLedger` answers what is out.
- The stock of an item is the sum of what lies at its places
  (`item_locations`). A place may hold zero pieces, so a used-up item keeps
  its place.
- Cabinets, boxes and items of a household share one counter
  (`households.last_number`); the number is what a label carries.
- A device that works offline numbers new things itself, from a block the
  counter skipped for it (`number_reservations`), and sends its changes later
  under a key each. `HandleOnce` stores the key in the same transaction as the
  change, so a change that arrives twice is carried out once.
- `EnsureHouseholdMember` serves a request only to members of the household
  of everything the URL names. Ids in a request body are validated against
  the household as well.
- Photos live on the private disk and are served through signed links that
  expire after a few hours.
