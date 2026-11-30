#!/bin/sh
set -e

mkdir -p storage/app/private storage/framework/cache storage/framework/sessions storage/framework/views storage/logs

if [ "${MIGRATE_ON_START:-false}" = "true" ]; then
    php artisan migrate --force
fi

php artisan optimize

exec "$@"
