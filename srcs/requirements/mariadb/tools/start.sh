#!/bin/sh
set -eu
: "${DB_NAME:?}" "${DB_USER:?}"
DB_PORT=${DB_PORT:-3306}
case "$DB_PORT" in 0*|*[!0-9]*|??????*) exit 1 ;; esac
[ "$DB_PORT" -le 65535 ] || exit 1
pass=$(cat /run/secrets/db_password)
case "$DB_NAME$DB_USER" in *[!a-zA-Z0-9_]*) exit 1 ;; esac
case "$DB_USER" in [Rr][Oo][Oo][Tt]) echo "Use a separate application user." >&2; exit 1 ;; esac
case "$pass" in ''|*[!a-f0-9]*) exit 1 ;; esac

if [ "${1:-}" = healthcheck ]; then
    # Check the application account over TCP without putting its password in argv.
    exec mariadb --defaults-file=/dev/stdin --protocol=tcp -h127.0.0.1 \
        --port="$DB_PORT" --user="$DB_USER" --database="$DB_NAME" \
        -Nse 'SELECT 1' >/dev/null <<EOF
[client]
password=$pass
EOF
fi

root_pass=$(cat /run/secrets/db_root_password)
case "$root_pass" in ''|*[!a-f0-9]*) echo "Invalid root secret." >&2; exit 1 ;; esac
[ "$root_pass" != "$pass" ] || { echo "Use distinct database passwords." >&2; exit 1; }
install -d -o mysql -g mysql /run/mysqld /var/lib/mysql
if [ ! -d /var/lib/mysql/mysql ]; then
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db
fi

# A separate marker upgrades existing sites without reinstalling WordPress.
if [ ! -f /var/lib/mysql/.inception-root-ready ]; then
    mariadbd --user=mysql --datadir=/var/lib/mysql --bootstrap <<SQL
FLUSH PRIVILEGES;
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$root_pass');
SQL
    touch /var/lib/mysql/.inception-root-ready
fi
unset root_pass

if [ ! -f /var/lib/mysql/.inception-ready ]; then
    # Bootstrap reads SQL on stdin and exits before the network server starts.
    mariadbd --user=mysql --datadir=/var/lib/mysql --bootstrap <<SQL
FLUSH PRIVILEGES;
CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS '$DB_USER'@'%' IDENTIFIED BY '$pass';
GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'%';
SQL
    touch /var/lib/mysql/.inception-ready
fi
unset pass
exec mariadbd --user=mysql --bind-address=0.0.0.0 --port="$DB_PORT"
