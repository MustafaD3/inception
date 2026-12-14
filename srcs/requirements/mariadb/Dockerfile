FROM debian:bookworm
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y \
    --no-install-recommends mariadb-server mariadb-client \
    && rm -rf /var/lib/apt/lists/*
COPY tools/start.sh /usr/local/bin/start-db
RUN chmod 755 /usr/local/bin/start-db
ENTRYPOINT ["/usr/local/bin/start-db"]
