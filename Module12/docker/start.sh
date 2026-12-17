#!/usr/bin/env bash
set -euo pipefail

# Configure Apache to listen on Render's $PORT (defaults to 10000)
PORT="${PORT:-10000}"
sed -ri "s/^Listen .*/Listen ${PORT}/" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:[0-9]+>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

# Optional Aiven MySQL inline CA certificate support
if [ -n "${MYSQL_ATTR_SSL_CA_CONTENT:-}" ]; then
    printf '%s\n' "${MYSQL_ATTR_SSL_CA_CONTENT}" > /tmp/mysql-ca.pem
    export MYSQL_ATTR_SSL_CA=/tmp/mysql-ca.pem
fi

mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache

php artisan config:clear
php artisan route:clear
php artisan config:cache
php artisan route:cache

# Run database migrations
php artisan migrate --force

# Seed initial demo data once if database is empty and SEED_IF_EMPTY=true
if [ "${SEED_IF_EMPTY:-true}" = "true" ]; then
    USER_COUNT=$(php artisan tinker --execute='echo \App\Models\User::count();' 2>/dev/null | tr -dc '0-9' || echo "1")
    if [ "${USER_COUNT:-1}" = "0" ]; then
        php artisan db:seed --force
    fi
fi

# Refresh future demo events once if no upcoming events exist
if [ "${SEED_EVENTS_IF_EMPTY:-true}" = "true" ]; then
    UPCOMING_COUNT=$(php artisan tinker --execute='echo \App\Models\Event::upcoming()->count();' 2>/dev/null | tr -dc '0-9' || echo "1")
    if [ "${UPCOMING_COUNT:-1}" = "0" ]; then
        php artisan db:seed --class=EventSeeder --force || true
    fi
fi

exec apache2-foreground
