#!/bin/sh
set -eu
: "${DOMAIN_NAME:?}"
export HTTPS_PORT=${HTTPS_PORT:-443} FPM_PORT=${FPM_PORT:-9000}
for port in "$HTTPS_PORT" "$FPM_PORT"; do
    case "$port" in 0*|*[!0-9]*|??????*) exit 1 ;; esac
    [ "$port" -le 65535 ] || exit 1
done
mkdir -p /etc/nginx/tls
if [ ! -s /etc/nginx/tls/site.key ] || [ ! -s /etc/nginx/tls/site.crt ]; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
      -subj "/CN=$DOMAIN_NAME" -addext "subjectAltName=DNS:$DOMAIN_NAME" \
      -keyout /etc/nginx/tls/site.key -out /etc/nginx/tls/site.crt
fi
envsubst '$DOMAIN_NAME $HTTPS_PORT $FPM_PORT' < /etc/nginx/site.conf.template > /etc/nginx/conf.d/site.conf
nginx -t
exec nginx -g 'daemon off;'
