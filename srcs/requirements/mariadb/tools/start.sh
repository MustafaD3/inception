#!/bin/sh
set -eu
: "${DB_NAME:?}" "${DB_USER:?}"
DB_PORT=${DB_PORT:-3306}
case "$DB_PORT" in 0*|*[!0-9]*|??????*) exit 1 ;; esac
[ "$DB_PORT" -le 65535 ] || exit 1
pass=$(cat /run/secrets/db_password)
case "$DB_NAME$DB_USER" in *[!a-zA-Z0-9_]*) exit 1 ;; esac
case "$pass" in ''|*[!a-f0-9]*) exit 1 ;; esac

install -d -o mysql -g mysql /run/mysqld /var/lib/mysql
if [ ! -d /var/lib/mysql/mysql ]; then
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql \
      --auth-root-authentication-method=socket --skip-test-db
fi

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
