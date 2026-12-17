# Inception user guide

## Start and stop the site

Open a terminal in the Debian VM. The commands below assume the repository is in `~/inception`. If you are setting up a new VM, complete [the developer setup](DEV_DOC.md) first.

```bash
cd ~/inception
make
make ps
```

Enter your Debian password if `sudo` asks. The first launch can take several minutes. Three services should be running. NGINX accepts HTTPS connections, WordPress displays the site and MariaDB stores posts, settings and accounts.

| Task | Command from the project root |
| --- | --- |
| Check configuration and prepare missing local files | `make check` |
| Start or rebuild | `make` |
| Show service status | `make ps` |
| Read the last 80 log lines per service | `make logs` |
| Stop and remove the containers and project network | `make down` |
| Recreate the containers and keep site data | `make re` |

The two named volumes retain your work. Their files are under `/home/mdalkili/data/db/files` and `/home/mdalkili/data/wp/files`. Deleting that data tree destroys the website. If startup reports old Docker storage, stop and use [the migration guide](DEV_DOC.md#2-prepare-storage). Avoid commands that remove volumes, including `docker compose down -v`.

## Open the site and sign in

Use a browser **inside the Debian VM**.

- Read the [WordPress site](https://mdalkili.42.fr/).
- Sign in to the [dashboard](https://mdalkili.42.fr/wp-admin/) with the administrator account to manage posts, media and users. A subscriber has limited access.

The local certificate is self-signed and may change when NGINX is recreated. A browser warning can mean the issuer is unknown. Check the address, hostname and certificate before entering a password. The verification command below uses the current certificate from the local NGINX container.

## Find and manage credentials

| Account | Username setting in `srcs/.env` | Local password file |
| --- | --- | --- |
| WordPress administrator | `WP_OWNER` | `secrets/wp_owner_password.txt` |
| WordPress subscriber | `WP_READER` | `secrets/wp_reader_password.txt` |
| WordPress database connection | `DB_USER` | `secrets/db_password.txt` |

The default WordPress administrator is `mdalkili42`. The subscriber is `mdalkili`. The Debian login and database account are separate from WordPress logins. Check the account names without displaying passwords.

```bash
grep -E '^(WP_OWNER|WP_READER)=' srcs/.env
```

Read only the file for the account you are authorized to use, in a private session. Keep the files out of Git and screenshots. For an existing WordPress account, change its password in **Users → Profile** or **Users → All Users** and update the corresponding local password file securely. Editing the file alone does not reset an existing account. Ask the developer to coordinate any database password change.

## Verify operation

Run this from the repository root after each recreation of NGINX. The commands use the required port 443. During a temporary port test, use the same port in the browser and both curl URLs, for example `https://mdalkili.42.fr:8443/wp-admin/`.

```bash
make ps
(
  set -e
  cert=$(mktemp)
  trap 'rm -f -- "$cert"' EXIT
  sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml exec -T nginx cat /etc/nginx/tls/site.crt > "$cert"
  curl --cacert "$cert" -sSI https://mdalkili.42.fr/
  curl --cacert "$cert" -sSI https://mdalkili.42.fr/wp-admin/
)
```

Expect a healthy database, three running services and a home page response of `200`. An unauthenticated request to the dashboard normally redirects to the login page. Check that the redirect stays on the correct domain.

To test persistence, save a draft and upload an image. Run `make down` followed by `make`. Once the site is ready, sign in again and check both the draft and the full-size image.

## If something goes wrong

| Symptom | First check |
| --- | --- |
| Site address cannot be found | Run `getent hosts mdalkili.42.fr` inside the VM. Check the hosts file on the computer running the browser. |
| Connection refused | Run `make ps` and check that NGINX publishes port 443. |
| 502 response | Allow time for the first WordPress download. Check `make logs` for PHP-FPM startup errors. |
| Login rejected | Verify the username and its role. The current database account may differ from the original setup values. |
| Unexpected setup wizard or missing posts | Stop making changes. Ask the developer to verify both volume paths and the selected database before starting a new installation. |
