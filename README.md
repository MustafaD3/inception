*This project has been created as part of the 42 curriculum by mdalkili.*

# Inception

## Description

Inception runs a WordPress site on a Debian virtual machine. One command builds three local images and starts the site at [https://mdalkili.42.fr](https://mdalkili.42.fr). Only NGINX publishes a host port. MariaDB keeps the site records, and a separate volume holds the WordPress files and uploads.

## Instructions

1. Use a Debian VM with Git, Make, Docker Engine, Buildx and the Docker Compose plugin. Clone this repository and open its root directory.
2. Follow the [developer setup](DEV_DOC.md) to configure the local hostname, the Docker data directory, `srcs/.env` and the three local secret files. Complete this before the first build.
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

`Makefile` invokes `srcs/docker-compose.yml`. Each service directory under `srcs/requirements/` contains a Dockerfile based on `debian:bookworm` and a `tools/start.sh` entrypoint. The NGINX template lives in `nginx/conf/site.conf.template` under that same directory tree. NGINX substitutes only the domain name so its own request variables remain intact.

On first startup MariaDB initializes the data directory, starts a temporary socket-only server and prepares the application database. Its health check waits until SQL succeeds and networking is enabled. WordPress checks existing files, tables and the reader account before running setup. Each startup script uses `exec` to hand control to the foreground service. The restart policy is `unless-stopped`.

### Design choices

| Comparison | Decision and reason |
| --- | --- |
| Virtual machines vs Docker | The VM has its own kernel and isolates the exercise from the physical computer. Containers share the VM kernel and give each service its own processes and filesystem. |
| Secrets vs environment variables | Names, URLs and email settings come from `.env`. Compose grants access to password files per service under `/run/secrets`. NGINX receives no database or account password. The source files and generated `wp-config.php` still need protection. |
| Docker network vs host network | A bridge network provides service-name lookup and separates container networking from the VM. Host networking shares the VM network namespace. Only the bridge setup is used here, with one published port. |
| Docker volumes vs bind mounts | Docker manages named volumes and reattaches them after container recreation. A bind mount maps a chosen host path directly into the container. This project uses two named volumes and sets the daemon data root on the dedicated VM to place them under `/home/mdalkili/data`. |

## Resources

- [Docker Engine on Debian](https://docs.docker.com/engine/install/debian/) and [daemon storage configuration](https://docs.docker.com/engine/daemon/) cover the host setup.
- [Compose startup order](https://docs.docker.com/compose/how-tos/startup-order/), [secrets](https://docs.docker.com/compose/how-tos/use-secrets/) and [volumes](https://docs.docker.com/engine/storage/volumes/) explain service dependencies, password files and persistence.
- [MariaDB initialization](https://mariadb.com/docs/server/clients-and-utilities/deployment-tools/mariadb-install-db), [WP-CLI commands](https://developer.wordpress.org/cli/commands/) and [NGINX FastCGI](https://nginx.org/en/docs/http/ngx_http_fastcgi_module.html) document the service configuration.

### AI assistance

ChatGPT and Codex helped interpret the assignment, draft the Makefile, Compose file, Dockerfiles, startup scripts and NGINX template, and prepare the documentation. They also helped diagnose package conflicts, the MariaDB health check, domain settings and WordPress roles. I tested the site in the VM, checked the running services and verified that a post and an uploaded image survived container recreation.
