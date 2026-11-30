# Organizer backend

The server of Organizer, a household inventory: cabinets, boxes and items with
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

1. Copy this directory to the server, rename `compose.production.yaml` to
   `compose.yaml` and `.env.production.example` to `.env`.
2. Edit `.env`: set `APP_URL` and a database password, then generate the key
   and put it into `APP_KEY`:

   ```sh
   docker compose build
   docker compose run --rm --no-deps app php artisan key:generate --show
   ```

3. Start it: `docker compose up -d`. The database is migrated on start.
4. Put a reverse proxy with TLS in front of port 8300 and enter its address
   in the app when signing in.

People create their account in the app. Set `REGISTRATION_ENABLED=false` once
everyone has one; after that an administrator adds people with

```sh
docker compose exec app php artisan user:create someone@example.org
```

The same command sets a new password for an existing account. "Forgot
password" in the app needs a working `MAIL_*` configuration.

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
