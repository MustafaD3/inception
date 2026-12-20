DC = sudo docker compose --env-file srcs/.env -f srcs/docker-compose.yml

.PHONY: all up down ps logs check re
all: up

up: check
	$(DC) up -d --build

down:
	$(DC) down

ps:
	$(DC) ps -a

logs:
	$(DC) logs --tail=80

check:
	$(DC) config -q

re: check
	$(DC) down
	$(DC) up -d --build
