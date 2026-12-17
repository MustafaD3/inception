#!/bin/sh
# Run from the project root on the dedicated Debian VM.
set -eu
umask 077
fail() { echo "$*" >&2; exit 1; }
data=/home/mdalkili/data
root=$(sudo docker info --format '{{.DockerRootDir}}')
root=$(sudo realpath -m "$root")
[ "$(sudo realpath -m "$data")" = "$data" ] || fail "Unexpected symlink in $data"
case "$root/" in "$data/"*) fail "Docker uses the project data directory. Follow DEV_DOC.md section 2 before continuing." ;; esac
case "$data/" in "$root/"*) fail "Choose a Docker root outside the project data tree." ;; esac
if sudo test -d "$data/volumes" || sudo test -d "$data/containers"; then
    fail "Old Docker storage detected. Preserve it and follow DEV_DOC.md section 2."
fi

set -- secrets/db_password.txt secrets/wp_owner_password.txt secrets/wp_reader_password.txt
volumes=$(sudo docker volume ls --format '{{.Name}}')
existing=no
for service in db wp; do
    path="$data/$service"
    for dir in lower files work; do
        [ "$(sudo realpath -m "$path/$dir")" = "$path/$dir" ] || fail "Unexpected symlink in $path"
    done
    if printf '%s\n' "$volumes" | grep -Fxq "inception_$service"; then
        options=$(sudo docker volume inspect "inception_$service" \
            --format '{{.Driver}} {{if .Options}}{{.Options.type}} {{.Options.device}} {{.Options.o}}{{end}}')
        [ "$options" = "local overlay overlay lowerdir=$path/lower,upperdir=$path/files,workdir=$path/work" ] \
            || fail "Incompatible inception_$service volume. See DEV_DOC.md section 2."
        existing=yes
    fi
    if sudo test -d "$path/files" && [ -n "$(sudo find "$path/files" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
        existing=yes
    fi
done
if [ "$existing" = yes ]; then
    for service in db wp; do
        sudo test -d "$data/$service/files" || fail "Missing $service storage. Restore the original data first."
    done
    if sudo test -f "$data/wp/files/wp-config.php" && ! sudo test -d "$data/db/files/mysql"; then
        fail "WordPress exists but its database is missing. Restore the database before starting."
    fi
    for file in srcs/.env "$@"; do
        if [ ! -s "$file" ]; then
            echo "Existing site detected. Restore the original $file before starting." >&2
            exit 1
        fi
    done
fi

mkdir -p secrets
chmod 700 secrets
if [ ! -e srcs/.env ]; then
    cp srcs/.env.example srcs/.env
fi
test -s srcs/.env
chmod 600 srcs/.env
for file in "$@"; do
    if [ ! -e "$file" ]; then
        password=$(openssl rand -hex 24)
        (set -C; printf '%s\n' "$password" > "$file")
        unset password
    fi
    if [ ! -s "$file" ]; then
        echo "Empty credential file: $file. Check the local setup." >&2
        exit 1
    fi
    chmod 600 "$file"
done

# Check the same interpolated values that Compose will pass to the services.
settings=$(sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml config --environment)
printf '%s\n' "$settings" | awk -F= '
    /^(DB_PORT|FPM_PORT|HTTPS_PORT)=/ && $2 != "" {
        if (NF != 2 || $2 !~ /^[1-9][0-9]*$/ || length($2) > 5 || $2 > 65535) {
            print "Invalid port in srcs/.env: " $1 > "/dev/stderr"
            exit 1
        }
    }'
unset settings
if ! sudo test -d "$data"; then
    sudo install -d -m 700 "$data"
fi
for service in db wp; do
    path="$data/$service"
    sudo mkdir -p "$path/lower" "$path/files" "$path/work"
done
echo "Local configuration and storage ready for mdalkili.42.fr."
