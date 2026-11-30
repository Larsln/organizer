#!/bin/sh
# Runs a command inside the app container: ./artisan.sh php artisan migrate
exec docker compose -p organizer-backend exec -T app "$@"
