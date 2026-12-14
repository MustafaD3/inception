FROM debian:bookworm
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y \
    --no-install-recommends ca-certificates curl php8.2-fpm php8.2-cli \
    php8.2-mysql php8.2-curl php8.2-xml php8.2-mbstring php8.2-gd \
    php8.2-zip mariadb-client unzip util-linux \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    -o /usr/local/bin/wp && chmod 755 /usr/local/bin/wp \
    && sed -i 's|^listen = .*|listen = 0.0.0.0:9000|' /etc/php/8.2/fpm/pool.d/www.conf
WORKDIR /var/www/html
COPY tools/start.sh /usr/local/bin/start-wp
RUN chmod 755 /usr/local/bin/start-wp
ENTRYPOINT ["/usr/local/bin/start-wp"]
