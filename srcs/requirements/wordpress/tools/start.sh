#!/bin/sh
set -eu
HTTPS_PORT=${HTTPS_PORT:-443}
DB_PORT=${DB_PORT:-3306}
FPM_PORT=${FPM_PORT:-9000}
for port in "$HTTPS_PORT" "$DB_PORT" "$FPM_PORT"; do
    case "$port" in 0*|*[!0-9]*|??????*) exit 1 ;; esac
    [ "$port" -le 65535 ] || exit 1
done
db_host="mariadb:$DB_PORT"
site_url="https://${DOMAIN_NAME:?}"
if [ "$HTTPS_PORT" != 443 ]; then
    site_url="$site_url:$HTTPS_PORT"
fi

mkdir -p /run/php
sed -i "s|^listen = .*|listen = 0.0.0.0:$FPM_PORT|" /etc/php/8.2/fpm/pool.d/www.conf
chown www-data:www-data /var/www/html
wpcli() {
    runuser -u www-data -- env HOME=/tmp /usr/local/bin/wp "$@"
}
wp_secret() {
    # WP-CLI can echo the completed --prompt command, including its password.
    if ! wpcli "$@" >/dev/null 2>&1; then
        echo "WP-CLI $1 $2 failed. Check the database connection and local settings." >&2
        exit 1
    fi
}

if [ ! -f wp-includes/version.php ]; then
    wpcli core download
fi
if [ ! -f wp-config.php ]; then
    wp_secret config create --dbname="$DB_NAME" --dbuser="$DB_USER" \
      --dbhost="$db_host" --prompt=dbpass < /run/secrets/db_password
    chmod 640 wp-config.php
else
    # Read the file before any command that connects to the database.
    current_host=$(wpcli config get DB_HOST --type=constant)
    if [ "$current_host" != "$db_host" ]; then
        wpcli config set DB_HOST "$db_host" --type=constant
        chmod 640 wp-config.php
    fi
fi
if ! wpcli core is-installed; then
    wp_secret core install --url="$site_url" --title="$WP_TITLE" \
      --admin_user="$WP_OWNER" --admin_email="$WP_OWNER_EMAIL" \
      --skip-email --prompt=admin_password < /run/secrets/wp_owner_password
fi
# The database volume survives container recreation and port changes.
wpcli option update home "$site_url"
wpcli option update siteurl "$site_url"

if ! wpcli user get "$WP_READER" --field=ID >/dev/null 2>&1; then
    wp_secret user create "$WP_READER" "$WP_READER_EMAIL" \
      --role=subscriber --prompt=user_pass < /run/secrets/wp_reader_password
fi
exec php-fpm8.2 -F
