#!/bin/sh
set -eu
: "${DOMAIN_NAME:?}"
mkdir -p /etc/nginx/tls
if [ ! -s /etc/nginx/tls/site.key ] || [ ! -s /etc/nginx/tls/site.crt ]; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
      -subj "/CN=$DOMAIN_NAME" -addext "subjectAltName=DNS:$DOMAIN_NAME" \
      -keyout /etc/nginx/tls/site.key -out /etc/nginx/tls/site.crt
fi
envsubst '$DOMAIN_NAME' < /etc/nginx/site.conf.template > /etc/nginx/conf.d/site.conf
nginx -t
exec nginx -g 'daemon off;'
