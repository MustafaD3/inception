# Inception developer guide

## 1. Prepare the VM

Use a dedicated Debian 12 or 13 VM with internet access, a normal user with sudo rights, and port 443 available. Build the service images from Debian 12 Bookworm. The VM login can differ from the 42 login.

```bash
sudo apt update
sudo apt install -y ca-certificates curl git make openssl
```

Install Docker Engine, the CLI, containerd, Buildx and the Compose plugin from the [official Debian installation guide](https://docs.docker.com/engine/install/debian/). Review conflicting distribution packages, including `docker-compose` and `docker-buildx`, before installing the plugins. Check the installation.

```bash
sudo systemctl enable --now docker
sudo docker version
sudo docker compose version
sudo docker buildx version
```

Clone the assigned Git repository into `~/inception` using its actual remote URL. Run all project commands from its root. In the VM, use `sudoedit /etc/hosts` to add or correct this record.

```text
127.0.0.1 mdalkili.42.fr
```

Verify with `getent hosts mdalkili.42.fr`. For a browser outside the VM, map the name on that machine to an address that reaches the VM's HTTPS port.

## 2. Set the Docker data directory before first use

The required path uses the **42 login**. The VM's Linux account and the WordPress administrator can have different names. Docker's `data-root` affects the whole daemon. On a populated machine, stop here and plan an offline backup and migration. A new path alone does not move existing volumes.

On a fresh, dedicated VM, create the parent directory with `sudo mkdir -p /home/mdalkili`. Use `sudoedit /etc/docker/daemon.json` to set the following property. Keep any unrelated settings in the same JSON object.

```json
{
  "data-root": "/home/mdalkili/data"
}
```

Validate before restarting. The final command must print `/home/mdalkili/data`.

```bash
sudo dockerd --validate --config-file=/etc/docker/daemon.json &&
sudo systemctl restart docker &&
sudo docker info --format '{{.DockerRootDir}}'
```

Docker manages the subdirectories. Do not change their ownership manually. Docker installations using the containerd image store may keep image layers separately under `/var/lib/containerd`.

## 3. Create the local configuration

Create `srcs/.env` on a new checkout. The example below is for a fresh installation. Preserve the current values for an existing deployment. Replace the sample email addresses with distinct addresses you control.

```ini
DOMAIN_NAME=mdalkili.42.fr
DB_NAME=inception
DB_USER=inception
WP_TITLE="Inception"
WP_OWNER=mdalkili42
WP_OWNER_EMAIL=owner@example.org
WP_READER=mdalkili
WP_READER_EMAIL=reader@example.org
```

Use simple SQL identifiers for `DB_NAME` and `DB_USER`. The administrator username must not contain `admin` in any letter case. Verify that the two WordPress logins are different.

On a **new installation**, generate the three secrets from the repository root. This block preserves existing files. The MariaDB script accepts only lowercase hexadecimal characters in its application password. Never regenerate secrets to repair a running site without coordinating the credentials already stored in the database and `wp-config.php`.

```bash
cd ~/inception
(
  set -eu
  umask 077
  mkdir -p secrets
  chmod 700 secrets
  chmod 600 srcs/.env
  for key in db_password wp_owner_password wp_reader_password; do
    file="secrets/$key.txt"
    if [ ! -e "$file" ]; then
      openssl rand -hex 24 > "$file"
    fi
    test -s "$file"
    chmod 600 "$file"
  done
)
git check-ignore srcs/.env secrets/*.txt
git ls-files -- srcs/.env 'secrets/*' '*.key'
```

The first Git check should list all four local files. The last command should print nothing. Review the staged files and history before pushing. Never commit a secret, a generated private key, a database dump or a copy of `wp-config.php`.

## 4. Build and start

```bash
make check
make
make ps
make logs
```

`make check` validates the Compose configuration. The default target runs `up -d --build` using the Compose file and environment file under `srcs/`. To use the same paths in a Bash session, define this helper from the repository root.

```bash
dc() { sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml "$@"; }
dc config --services
dc build
dc up -d
dc ps -a
```

The build contexts are `srcs/requirements/mariadb`, `wordpress` and `nginx` under the same parent. Each produces a local image with an explicit `:inception` tag. The first WordPress startup needs network access to download the core files.

1. MariaDB initializes an empty data directory. A temporary server accepts socket connections only. A marker called `.inception-ready` records successful provisioning. The persistent server starts on port 3306.
2. Compose waits for the database health check. WordPress prepares `wp-config.php`, creates the site and subscriber if missing, then starts PHP-FPM on port 9000.
3. NGINX starts after the WordPress container starts. It generates a local certificate, renders the domain in the site template and serves HTTPS on 443. Check HTTP readiness separately because startup order does not guarantee PHP is already accepting requests.

## 5. Operate and inspect

Run these commands in the shell where `dc` was defined.

```bash
dc logs --tail=60 wordpress
dc exec nginx nginx -t
dc exec wordpress php-fpm8.2 -t
dc exec -u www-data wordpress wp core is-installed
dc exec -u www-data wordpress wp user list --fields=ID,user_login,roles
dc exec -u www-data wordpress wp option get home
dc exec -u www-data wordpress wp option get siteurl
dc exec mariadb mariadb --protocol=socket -uroot -e 'SHOW DATABASES;'
sudo docker network inspect inception_inception --format '{{range .Containers}}{{println .Name}}{{end}}'
sudo docker volume inspect inception_db inception_wp --format '{{.Name}} {{.Mountpoint}} {{json .Options}}'
```

Use `dc stop` and `dc start` to pause and resume the existing containers. Use `make down` and `make` to recreate the stack. `make re` runs both. After rebuilding a backend on its own, check the dependent services and recreate NGINX if its upstream address is stale.

**Configuration changes.** Run `make` after editing the Compose environment. Existing WordPress users, roles, URLs and database passwords persist in the database. Verify them separately. For example, a role change can be made with `wp user set-role` inside the WordPress container. Confirm access with the intended administrator before downgrading another account. A changed login or role does not change the email address associated with that user ID. Verify email ownership before using password recovery.

## 6. Storage and recovery

| Named volume | Container mount | Expected location in the VM |
| --- | --- | --- |
| `inception_db` | MariaDB at `/var/lib/mysql` | `/home/mdalkili/data/volumes/inception_db/_data` |
| `inception_wp` | WordPress at `/var/www/html`, read-only for NGINX | `/home/mdalkili/data/volumes/inception_wp/_data` |

Both are Docker local volumes. Compose does not use bind options for either. Database records include posts, accounts and settings. The other volume holds WordPress code, configuration and uploaded files.

Before a storage migration, record the volume locations, stop writers and make a protected backup of both volumes and the local configuration. Keep the old copy until you have checked a known post, an uploaded image, both account roles and HTTPS. Keep backups outside Git. See [Docker's volume backup and restore instructions](https://docs.docker.com/engine/storage/volumes/#back-up-restore-or-migrate-data-volumes).

If data appears missing after a path change, stop the new stack and confirm the active daemon data root before allowing further writes. Avoid `down -v` and volume pruning. Test a clean installation on a separate VM, using the committed files and newly generated secrets. Follow the [user checks](USER_DOC.md) to verify HTTPS and persistence.
