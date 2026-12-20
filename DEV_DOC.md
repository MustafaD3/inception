# Inception developer guide

## 1. Prepare the VM

Use a Debian 12 or 13 VM with sudo, internet access, OverlayFS and free port 443. Install [Docker Engine, Buildx and Compose](https://docs.docker.com/engine/install/debian/).

```bash
sudo apt update
sudo apt install -y git make openssl curl
sudo systemctl enable --now docker
sudo docker compose version
```

Map `127.0.0.1 mdalkili.42.fr` in `/etc/hosts`. Clone the project and open the directory containing `Makefile`.

## 2. Prepare storage

Use the default Docker data root and a local filesystem such as ext4. The local volume driver uses [OverlayFS](https://docs.kernel.org/filesystems/overlayfs.html) with an empty lower layer and a separate work directory per volume. The writable layers persist across `make down` and rebuilds.

| Volume | Container path | VM directory |
| --- | --- | --- |
| `inception_db` | `/var/lib/mysql` | `/home/mdalkili/data/db/files` |
| `inception_wp` | `/var/www/html` (read-only in NGINX) | `/home/mdalkili/data/wp/files` |

Check `sudo docker info --format '{{.DockerRootDir}}'`. If Docker uses `/home/mdalkili/data` as its own storage, back up the VM and separate the two storage locations before continuing.

## 3. Prepare local files manually

**Existing site:** Removing Docker volumes can leave the VM directories above intact. Restore the original `srcs/.env` and `secrets/` in the new clone before running `make`. New password files cannot reset existing database accounts. For an older site that still uses socket authentication for root, back up the site and create only the missing root secret with `(umask 077; set -C; openssl rand -hex 24 > secrets/db_root_password.txt)`.

**Fresh site only:** From the repository root on a VM with no previous site data, run these commands in Bash. The block stops if a local configuration or password file already exists.

```bash
(
  set -eC
  umask 077
  cat srcs/.env.example > srcs/.env
  mkdir -p secrets
  chmod 700 secrets
  for name in db db_root wp_owner wp_reader; do
    openssl rand -hex 24 > "secrets/${name}_password.txt"
  done
  sudo install -d -m 700 /home/mdalkili/data
  sudo mkdir -p /home/mdalkili/data/{db,wp}/{lower,files,work}
)
```

Review the two email addresses in `srcs/.env`. Keep this file and all four [password files](USER_DOC.md#sign-in) out of Git.

## 4. Build and run

```bash
make
make ps
```

`make` validates Compose and runs `up -d --build`. For direct control, use Compose from the project root.

```bash
dc() { sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml "$@"; }
dc up -d --build
dc logs --tail=30
dc exec -u www-data wordpress wp user list --fields=user_login,roles
dc exec wordpress mariadb -h mariadb -u inception -p -e 'SHOW TABLES;' inception
dc exec mariadb mariadb -u root -p -e 'SHOW DATABASES;'
sudo docker volume inspect inception_db inception_wp
```

Use the application password for the first SQL command and the root password for the second. The health check uses the application account over TCP. In volume details, `upperdir` identifies the VM directory.

For a temporary port test, change `HTTPS_PORT`, `DB_PORT` or `FPM_PORT` in `srcs/.env` and run `make re`. Restore `443`, `3306` and `9000` respectively, then run `make re` again. Only HTTPS is published.
