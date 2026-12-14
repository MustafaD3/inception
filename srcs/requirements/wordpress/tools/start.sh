#!/bin/sh
set -eu
mkdir -p /run/php
chown www-data:www-data /var/www/html
wpcli() {
    runuser -u www-data -- env HOME=/tmp /usr/local/bin/wp "$@"
}

if [ ! -f wp-includes/version.php ]; then
    wpcli core download
fi
if [ ! -f wp-config.php ]; then
    wpcli config create --dbname="$DB_NAME" --dbuser="$DB_USER" \
      --dbhost=mariadb:3306 --prompt=dbpass < /run/secrets/db_password
    chmod 640 wp-config.php
fi
if ! wpcli core is-installed; then
    wpcli core install --url="https://$DOMAIN_NAME" --title="$WP_TITLE" \
      --admin_user="$WP_OWNER" --admin_email="$WP_OWNER_EMAIL" \
      --skip-email --prompt=admin_password < /run/secrets/wp_owner_password
fi
if ! wpcli user get "$WP_READER" --field=ID >/dev/null 2>&1; then
    wpcli user create "$WP_READER" "$WP_READER_EMAIL" \
      --role=subscriber --prompt=user_pass < /run/secrets/wp_reader_password
fi
exec php-fpm8.2 -F
