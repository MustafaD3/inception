*This project has been created as part of the 42 curriculum by mdalkili.*

# Inception

## Description

Inception runs a WordPress site on a Debian virtual machine. One command builds three local images and starts the site at [https://mdalkili.42.fr](https://mdalkili.42.fr). Only NGINX publishes a host port. MariaDB keeps the site records, and a separate volume holds the WordPress files and uploads.

## Instructions

1. Use a Debian VM with Git, Make, Docker Engine, Buildx and the Docker Compose plugin. Clone this repository and open its root directory.
2. Follow [the developer guide](DEV_DOC.md) to configure local name resolution and storage for the 42 login `mdalkili`. On a new VM, run `make setup` once. Review the local email addresses in `srcs/.env` before installation. Keep `srcs/.env` and `secrets/` out of Git.
3. Run the following commands from the directory containing `Makefile`.

```bash
make check
make
make ps
```

The first startup downloads WordPress and creates the database and two accounts. Wait for MariaDB to report `healthy` and for PHP-FPM to accept requests. Open the [site](https://mdalkili.42.fr) or [admin dashboard](https://mdalkili.42.fr/wp-admin/). The certificate is self-signed. See [the user guide](USER_DOC.md) for verification and login instructions.

Run `make logs` for recent logs. Run `make down` to remove the service containers and network while retaining both named volumes. Run `make` to bring the site back.

## Project description

### How a request reaches WordPress

| Service | Image built locally | Role |
| --- | --- | --- |
| `nginx` | `nginx:inception` | Terminates HTTPS on 443 with TLS 1.2 or 1.3, serves static files and forwards PHP requests to `wordpress:9000`. |
| `wordpress` | `wordpress:inception` | Uses WP-CLI to configure the site and PHP-FPM 8.2 to run PHP. Connects to `mariadb:3306`. |
| `mariadb` | `mariadb:inception` | Stores WordPress tables and grants the application user access to the project database. Local database administration uses a Unix socket. |

`Makefile` invokes `srcs/docker-compose.yml`. Each service directory under `srcs/requirements/` contains a Dockerfile based on `debian:bookworm` and a `tools/start.sh` entrypoint. The NGINX template lives in `nginx/conf/site.conf.template` under that same directory tree. NGINX substitutes `DOMAIN_NAME`, `HTTPS_PORT` and `FPM_PORT` and preserves its request variables. The table shows the mandatory defaults. For a temporary port change, see the [developer guide](DEV_DOC.md#5-operate-and-inspect).

On first startup MariaDB initializes the data directory, runs the application SQL in a foreground `mariadbd --bootstrap` process and then starts the network server. Its health check verifies that SQL succeeds and networking is enabled on `DB_PORT`. WordPress sets the PHP-FPM listener from `FPM_PORT` and updates the database address in the persistent `wp-config.php` before checking the tables and reader account. At startup it sets the home and site URLs from `DOMAIN_NAME` and `HTTPS_PORT` (443 by default). Each startup script uses `exec` to hand control to the foreground service. The restart policy is `unless-stopped`.

### Design choices

| Comparison | Decision and reason |
| --- | --- |
| Virtual machines vs Docker | The VM has its own kernel and isolates the exercise from the physical computer. Containers share the VM kernel and give each service its own processes and filesystem. |
| Secrets vs environment variables | Names, URLs and email settings come from `.env`. Compose grants access to password files per service under `/run/secrets`. NGINX has no direct secret mounts. Its read-only site volume includes the generated `wp-config.php`, which contains database credentials. Protect that file and the local secrets. |
| Docker network vs host network | A bridge network provides service-name lookup and separates container networking from the VM. Host networking shares the VM network namespace. Only the bridge setup is used here, with one published port. |
| Docker volumes vs bind mounts | Docker manages named volumes and reattaches them after container recreation. A bind mount maps a chosen host path directly into the container. The Docker local driver mounts an OverlayFS filesystem for each named volume. Each has an empty lower directory and stores changes in its own upper directory under `/home/mdalkili/data`. Docker keeps its own records outside that tree. |

## Resources

- [Docker Engine on Debian](https://docs.docker.com/engine/install/debian/) and [Linux OverlayFS](https://docs.kernel.org/filesystems/overlayfs.html) cover the host setup.
- [Compose startup order](https://docs.docker.com/compose/how-tos/startup-order/), [secrets](https://docs.docker.com/compose/how-tos/use-secrets/) and [volumes](https://docs.docker.com/engine/storage/volumes/) explain service dependencies, password files and persistence.
- [MariaDB initialization](https://mariadb.com/docs/server/clients-and-utilities/deployment-tools/mariadb-install-db), [WP-CLI commands](https://developer.wordpress.org/cli/commands/) and [NGINX FastCGI](https://nginx.org/en/docs/http/ngx_http_fastcgi_module.html) document the service configuration.

### AI assistance

ChatGPT and Codex helped interpret the assignment, draft the Makefile, Compose file, Dockerfiles, startup scripts and NGINX template, and prepare the documentation. They also helped diagnose package conflicts, the MariaDB health check, domain settings and WordPress roles. Codex helped prepare the local setup helper, Git exclusions, volume layout, foreground database initialization and port handling. I tested the site in the VM, checked the running services and verified that a post and an uploaded image survived container recreation.
