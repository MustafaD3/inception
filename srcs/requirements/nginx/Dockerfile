FROM debian:bookworm
RUN apt-get update && apt-get install -y --no-install-recommends \
    nginx openssl gettext-base && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/nginx/sites-enabled/default
COPY conf/site.conf.template /etc/nginx/site.conf.template
COPY tools/start.sh /usr/local/bin/start-nginx
RUN chmod 755 /usr/local/bin/start-nginx
ENTRYPOINT ["/usr/local/bin/start-nginx"]
