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

## 2. Prepare storage

Use a dedicated Debian VM with rootful Docker, Linux OverlayFS and a local filesystem such as ext4 under `/home/mdalkili`. On a **fresh VM**, keep the standard Docker data root. Verify it with `sudo docker info --format '{{.DockerRootDir}}'`. If necessary, load the kernel module with `sudo modprobe overlay`. Continue to section 3.

Compose uses the Docker local volume driver with `type: overlay` and `device: overlay`. Each mount has an empty lower directory, a persistent upper directory called `files` and a separate work directory on the same filesystem. Docker performs the mount. The two services sharing the WordPress volume use the same mounted filesystem. No bind option or host mount command is used. Docker stores volume metadata under its own data root. See [Docker volume driver options](https://docs.docker.com/engine/storage/volumes/) and [Linux OverlayFS](https://docs.kernel.org/filesystems/overlayfs.html).

### Existing VM with the old Docker data root

Only use this procedure if the current Docker root is exactly `/home/mdalkili/data` and the two old named volumes use the previous layout. Run these steps on the **old, dedicated VM**. Keep the original `srcs/.env` and `secrets/`. Starting from a new Git clone does not restore them. Stop if the VM hosts unrelated containers, if any path is different, if the old directory is a mount point or if the additional disk space is unavailable.

1. Take a powered-off VM snapshot or a verified backup outside the VM. After starting the VM, check the old paths. Keep a separate secure copy of the original local configuration and passwords. Stop all writers with `make down`. This target works without the new setup check.

```bash
sudo docker info --format '{{.DockerRootDir}}'
sudo docker volume inspect inception_db inception_wp --format '{{.Name}} {{.Mountpoint}} {{json .Options}}'
make down
sudo docker ps -a
sudo du -sh /home/mdalkili/data/volumes/inception_{db,wp}/_data
df -h /home/mdalkili
```

2. With Docker stopped, preserve the old directory intact outside the project tree. The checks below expect the original database marker and WordPress configuration. They stop if either destination already exists. Run each block only if the previous one succeeded.

```bash
(
  set -eu
  old=/home/mdalkili/data
  saved=/home/mdalkili/docker-before-inception
  test "$(sudo docker info --format '{{.DockerRootDir}}')" = "$old"
  test -z "$(sudo docker ps -aq)"
  sudo test -f "$old/volumes/inception_db/_data/.inception-ready"
  sudo test -f "$old/volumes/inception_wp/_data/wp-config.php"
  sudo test ! -e "$saved"
  sudo test ! -e /var/lib/docker-inception
  sudo systemctl stop docker.socket docker.service
  sudo mv -T --no-clobber "$old" "$saved"
  sudo test ! -e "$old"
)
```

3. Use `sudoedit /etc/docker/daemon.json` to change only the old `data-root` property to `"/var/lib/docker-inception"`. Keep the rest of the JSON. Leave the saved directory outside the new storage tree. Copy the two offline data directories with numeric ownership and permissions intact.

```bash
(
  set -eu
  data=/home/mdalkili/data
  saved=/home/mdalkili/docker-before-inception/volumes
  sudo dockerd --validate --config-file=/etc/docker/daemon.json
  sudo test ! -e "$data"
  sudo install -d -m 700 "$data"
  for service in db wp; do
    sudo mkdir -p "$data/$service"
    sudo cp -a "$saved/inception_${service}/_data" "$data/$service/files"
  done
  sudo systemctl start docker
  test "$(sudo docker info --format '{{.DockerRootDir}}')" = /var/lib/docker-inception
)
```

4. Complete sections 3–5 with the original configuration. Verify an old post, uploaded media, logins and both ports between services. Keep the backup. If a step fails, stop before starting a new site. Restore the offline snapshot if necessary. Never merge two database directories.

## 3. Create the local configuration

On a **fresh VM**, run `make setup` from the repository root after steps 1 and 2. It rejects the old Docker data root and incompatible volumes, prepares the OverlayFS directories, copies `srcs/.env.example` to `srcs/.env` if missing and uses OpenSSL to create three separate local passwords. It preserves existing settings and passwords. If a project volume exists and local files are missing, restore the configuration and secrets for that site before starting.

The 42 login is `mdalkili`. Both the host mapping and the local domain use `mdalkili.42.fr`. The WordPress administrator is `mdalkili42` and the subscriber is `mdalkili`. The administrator name must avoid `admin` in any letter case. Edit the two distinct example email addresses in `srcs/.env` before the first install. Keep them local.

The setup script runs with a private umask. It uses `openssl rand -hex 24` for new passwords. The database startup script accepts lowercase hexadecimal digits. Passwords stay in `secrets/db_password.txt`, `secrets/wp_owner_password.txt` and `secrets/wp_reader_password.txt`. Never regenerate a password without updating the associated account and any stored configuration.

Check the Git rules in each clone before committing.

```bash
git check-ignore srcs/.env secrets/*.txt
git ls-files -- srcs/.env 'secrets/*' '*.key'
git log --all --oneline -- srcs/.env 'secrets/*' '*.key'
```

The first command should list all four local files. The other two should print nothing in a clean repository. Track `srcs/.env.example`, `.gitignore` and `.gitattributes`. Keep real credentials, private keys, database dumps and generated WordPress files out of Git. Review the staged changes and history before pushing. If a password was committed, replace it in the application and on disk. Adding an ignore rule cannot remove an old commit.

## 4. Build and start

```bash
make check
make
make ps
make logs
```

`make check` first runs `make setup` and then validates the Compose configuration. `make` and `make re` run those checks as well. The default target runs `up -d --build` using the Compose file and environment file under `srcs/`. To use the same paths in a Bash session, define this helper from the repository root.

```bash
dc() { sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml "$@"; }
dc config --services
dc build
dc up -d
dc ps -a
```

The build contexts are `srcs/requirements/mariadb`, `wordpress` and `nginx` under the same parent. Each produces a local image with an explicit `:inception` tag. The first WordPress startup needs network access to download the core files.

1. MariaDB initializes an empty data directory. `mariadbd --bootstrap` executes the initial SQL in the foreground. Only a successful exit creates `.inception-ready`. The server then starts on `DB_PORT` (3306 by default).
2. Compose waits for the database health check. WordPress prepares `wp-config.php` and updates `DB_HOST` before its first database check. It creates the site and subscriber if missing, then starts PHP-FPM on `FPM_PORT` (9000 by default).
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

Use `dc stop` and `dc start` to pause and resume the existing containers. Use `make down` and `make` to recreate the stack. `make re` validates first, then removes the containers and builds and starts them again. After rebuilding a backend on its own, check the dependent services and recreate NGINX if its upstream address is stale.

### Changing one port during a demonstration

Use `srcs/.env`. Keep `DOMAIN_NAME=mdalkili.42.fr` without a port. If an older file lacks `DB_PORT` or `FPM_PORT`, the defaults below apply. Add the missing setting when changing that port. Every port must be a decimal integer from 1 to 65535 without a leading zero. Set only the requested variable and run `make re`. That checks the configuration, recreates the containers and builds the images while keeping the volumes.

| Variable | Default | Example | What changes |
| --- | --- | --- | --- |
| `HTTPS_PORT` | 443 | 8443 | Host port and NGINX listener, plus WordPress `home` and `siteurl`. Open `https://mdalkili.42.fr:8443/` for this example. |
| `DB_PORT` | 3306 | 3307 | MariaDB listener and health check, plus `DB_HOST` in new and existing WordPress configuration. |
| `FPM_PORT` | 9000 | 9001 | PHP-FPM listener and NGINX FastCGI upstream. |

Only HTTPS is published. The two internal ports stay inside the Compose network. Verify the active settings after the services start.

```bash
dc ps
dc exec mariadb mariadb --protocol=socket -uroot -Nse 'SELECT @@port'
dc exec -u www-data wordpress wp config get DB_HOST
dc exec wordpress grep '^listen = ' /etc/php/8.2/fpm/pool.d/www.conf
dc exec nginx grep -E 'listen |fastcgi_pass' /etc/nginx/conf.d/site.conf
dc exec -u www-data wordpress wp option get home
dc exec -u www-data wordpress wp option get siteurl
```

Restore the three defaults and run `make re` again after the demonstration. Verify HTTPS with the current certificate as described in [USER_DOC.md](USER_DOC.md). Absolute URLs embedded in existing posts are left untouched. The mandatory configuration publishes only 443.

**Configuration changes.** Run `make` after editing the Compose environment. Existing WordPress users, roles and database passwords persist in the database. Verify them separately. For example, a role change can be made with `wp user set-role` inside the WordPress container. Confirm access with the intended administrator before downgrading another account. A changed login or role does not change the email address associated with that user ID. Verify email ownership before using password recovery.

## 6. Storage and recovery

| Named volume | Container mount | Expected location in the VM |
| --- | --- | --- |
| `inception_db` | MariaDB at `/var/lib/mysql` | `/home/mdalkili/data/db/files` |
| `inception_wp` | WordPress at `/var/www/html`, read-only for NGINX | `/home/mdalkili/data/wp/files` |

Both are Docker local volumes. Inspect `Options.o` for the `upperdir` paths shown above. `Mountpoint` is the Docker-managed mount location under its own data root. Never modify the lower, upper or work directories while the volume is mounted. Deleting `/home/mdalkili/data` destroys the project files. Database records include posts, accounts and settings. The other volume holds WordPress code, configuration and uploaded files.

Before a storage migration, record the volume locations, stop writers and make a protected backup of both volumes and the local configuration. Keep the old copy until you have checked a known post, an uploaded image, both account roles and HTTPS. Keep backups outside Git. See [Docker's volume backup and restore instructions](https://docs.docker.com/engine/storage/volumes/#back-up-restore-or-migrate-data-volumes).

If data appears missing after a path change, stop the new stack and confirm the named volume options and upper directories before allowing further writes. Avoid `down -v` and volume pruning. Test a clean installation on a separate VM, using the committed files and newly generated secrets. Follow the [user checks](USER_DOC.md) to verify HTTPS and persistence.
