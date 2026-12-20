# Using Inception

NGINX serves the site over HTTPS. WordPress manages pages and media. MariaDB stores posts, settings and users.

## Start and stop

After [manual preparation](DEV_DOC.md), open a terminal in the project folder on the VM.

| Command | Action |
| --- | --- |
| `make` | Build and start the site |
| `make ps` | Check all three services |
| `make logs` | Read recent messages |
| `make down` | Stop the site and keep its data |

## Sign in

Open the [site](https://mdalkili.42.fr/) or [dashboard](https://mdalkili.42.fr/wp-admin/) in the VM. The local certificate is self-signed. Verify the address and certificate before signing in.

| Account | Default login | Password file |
| --- | --- | --- |
| Administrator | `mdalkili42` | `secrets/wp_owner_password.txt` |
| Subscriber | `mdalkili` | `secrets/wp_reader_password.txt` |
| WordPress database | `inception` | `secrets/db_password.txt` |
| MariaDB administrator | `root` | `secrets/db_root_password.txt` |

Read passwords privately. To change a WordPress password, use **Users → Profile**, then update its local file. Editing the file alone leaves the account unchanged. Keep passwords out of Git and coordinate database changes with the developer.

## Verify the site

1. Run `make ps`. Expect three running services and a healthy MariaDB. If the site stays unavailable, check `make logs`.
2. As administrator, edit a page and verify it in the browser. As subscriber, comment on a post with comments enabled.
3. Reboot the VM, run `make` again and check that the changes remain.
