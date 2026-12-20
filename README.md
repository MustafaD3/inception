*This project has been created as part of the 42 curriculum by mdalkili.*

# Inception

## Description

Inception runs a WordPress site on a Debian VM. Docker Compose separates the web server, PHP application and database. Only NGINX publishes a port, HTTPS on 443.

## Instructions

Follow the [manual instructions](DEV_DOC.md) to prepare the VM, `srcs/.env`, passwords and storage before the first run. From the repository root, run `make` and check `make ps`. Open [mdalkili.42.fr](https://mdalkili.42.fr/). Use `make down` to stop the site and keep its data. See the [user guide](USER_DOC.md) for sign-in and checks.

## Project description

The Makefile runs `srcs/docker-compose.yml`. Each service in `srcs/requirements/` has a Debian Bookworm Dockerfile and a `tools/start.sh` script.

- NGINX loads a TLS 1.2/1.3 configuration from a template and serves static files.
- PHP-FPM handles PHP requests at `wordpress:9000`. WP-CLI installs WordPress once MariaDB is healthy.
- MariaDB stores posts, settings and accounts at `mariadb:3306`.

| Choice | Why |
| --- | --- |
| Virtual machines vs Docker | The VM has its own kernel. Containers share that kernel and isolate the three services. |
| Secrets vs environment variables | Environment variables set names and ports. Compose mounts password files in the services that need them. |
| Docker network vs host network | A bridge provides service names and separate network namespaces. Host mode shares the VM's network. |
| Docker volumes vs bind mounts | Docker manages two named volumes across container replacements. A bind mount would map a host path directly. |

## Resources

[Docker Compose](https://docs.docker.com/compose/) · [NGINX FastCGI](https://nginx.org/en/docs/http/ngx_http_fastcgi_module.html) · [WP-CLI](https://developer.wordpress.org/cli/commands/) · [MariaDB initialization](https://mariadb.com/docs/server/clients-and-utilities/deployment-tools/mariadb-install-db)

ChatGPT and Codex helped draft the Makefile, Compose file, Dockerfiles, scripts, NGINX configuration and guides. They also helped debug startup, storage, port changes and WordPress roles.
