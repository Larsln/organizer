#!/bin/sh
# Sets up an Organizer server in this directory: writes .env with fresh secrets, builds the
# image and starts it. Run it once, on the machine that is to be the server:
#
#     ./setup.sh https://organizer.example.org
#
# The address is the one the app will reach the server under. PORT=8080 ./setup.sh … listens
# on another port than 8300.
set -eu
cd "$(dirname "$0")"

url=${1:-}
if [ -z "$url" ]; then
    echo "Usage: ./setup.sh <address the app reaches this server under>" >&2
    echo "For example: ./setup.sh https://organizer.example.org" >&2
    exit 2
fi
if [ -e .env ]; then
    echo "There is a .env here already, so this server seems to be set up. Nothing was changed." >&2
    echo "Start it with: docker compose -f compose.production.yaml up -d" >&2
    exit 1
fi
command -v docker >/dev/null || { echo "Docker is not installed." >&2; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "The Compose plugin of Docker is missing." >&2; exit 1; }
command -v openssl >/dev/null || { echo "openssl is not installed." >&2; exit 1; }

port=${PORT:-8300}
key="base64:$(openssl rand -base64 32)"
password=$(openssl rand -hex 24)

# The values hold no "|", so it can separate the parts of the replacements.
umask 077
sed -e "s|^APP_KEY=.*|APP_KEY=$key|" \
    -e "s|^APP_URL=.*|APP_URL=$url|" \
    -e "s|^DB_PASSWORD=.*|DB_PASSWORD=$password|" \
    .env.production.example > .env
printf '\n# The port the server listens on, on this machine.\nPORT=%s\n' "$port" >> .env

docker compose -f compose.production.yaml up -d --build

echo "Waiting for the server to answer ..."
tries=0
until docker compose -f compose.production.yaml exec -T app php -r 'exit(@file_get_contents("http://localhost/api/v1/server") === false ? 1 : 0);' 2>/dev/null; do
    tries=$((tries + 1))
    if [ "$tries" -ge 60 ]; then
        echo "The server does not answer. Look at: docker compose -f compose.production.yaml logs app" >&2
        exit 1
    fi
    sleep 2
done

cat <<EOF

The Organizer server runs on port $port of this machine.

Next:
  1. Make it reachable under $url. In the home network that can be
     http://<address of this machine>:$port; from outside it needs a reverse
     proxy with a valid TLS certificate in front of port $port.
  2. Open the app, enter the address and create your account.
  3. Once everyone has an account, set REGISTRATION_ENABLED=false in .env and
     run: docker compose -f compose.production.yaml up -d

The secrets of this server are in .env. Keep a copy of it with your backups.
EOF
