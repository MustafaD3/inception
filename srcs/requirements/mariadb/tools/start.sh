#!/bin/sh
set -eu
: "${DB_NAME:?}" "${DB_USER:?}"
pass=$(cat /run/secrets/db_password)
case "$DB_NAME$DB_USER" in *[!a-zA-Z0-9_]*) exit 1 ;; esac
case "$pass" in ''|*[!a-f0-9]*) exit 1 ;; esac

install -d -o mysql -g mysql /run/mysqld /var/lib/mysql
if [ ! -d /var/lib/mysql/mysql ]; then
    mariadb-install-db --user=mysql --datadir=/var/lib/mysql \
      --auth-root-authentication-method=socket --skip-test-db
fi

if [ ! -f /var/lib/mysql/.inception-ready ]; then
    mariadbd --user=mysql --skip-networking &
    pid=$!
    for attempt in $(seq 1 30); do
        if mariadb --protocol=socket -uroot -e "SELECT 1" >/dev/null 2>&1; then
            break
        fi
        sleep 1
    done
    mariadb --protocol=socket -uroot <<SQL
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS '$DB_USER'@'%' IDENTIFIED BY '$pass';
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'%';
SQL
    mariadb-admin --protocol=socket -uroot shutdown
    wait "$pid"
    touch /var/lib/mysql/.inception-ready
fi
unset pass
exec mariadbd --user=mysql --bind-address=0.0.0.0 --port=3306
