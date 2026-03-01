#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/provision-nginx.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/nginx.done"

UPSTREAM_HOST="app01"
UPSTREAM_PORT=8080

log(){ echo -e "\n[$(date -Is)] $*"; }

retry(){
  local -r max="$1"; shift
  local n=1 delay=3
  until "$@"; do
    if (( n >= max )); then
      log "FAILED after $n attempts: $*"
      return 1
    fi
    log "Retry $n/$max failed: $* (sleep ${delay}s)"
    sleep "$delay"
    n=$((n+1))
    delay=$((delay*2))
    if (( delay > 30 )); then delay=30; fi
  done
}

wait_for_port(){
  local host="$1" port="$2" timeout="${3:-240}"
  local end=$((SECONDS+timeout))
  while (( SECONDS < end )); do
    if timeout 2 bash -c ">/dev/tcp/${host}/${port}" 2>/dev/null; then
      log "Reachable: ${host}:${port}"
      return 0
    fi
    sleep 2
  done
  log "Timeout waiting for ${host}:${port}"
  return 1
}

log "==> Nginx provisioning started"
mkdir -p "$MARK_DIR"

log "Waiting for upstream Tomcat (${UPSTREAM_HOST}:${UPSTREAM_PORT})"
wait_for_port "$UPSTREAM_HOST" "$UPSTREAM_PORT" 300

export DEBIAN_FRONTEND=noninteractive
retry 5 apt-get update -y
retry 5 apt-get install -y nginx

SITE_NAME="vproapp"
SITE_AVAIL="/etc/nginx/sites-available/${SITE_NAME}"
SITE_ENABLED="/etc/nginx/sites-enabled/${SITE_NAME}"

cat > "$SITE_AVAIL" <<EOF
upstream vproapp {
  server ${UPSTREAM_HOST}:${UPSTREAM_PORT};
  keepalive 32;
}

server {
  listen 80 default_server;
  listen [::]:80 default_server;

  access_log /var/log/nginx/vproapp.access.log;
  error_log  /var/log/nginx/vproapp.error.log;

  location / {
    proxy_pass http://vproapp;
    proxy_http_version 1.1;
    proxy_set_header Connection "";
    proxy_set_header Host \$host;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto \$scheme;
  }
}
EOF

rm -f /etc/nginx/sites-enabled/default || true
ln -sf "$SITE_AVAIL" "$SITE_ENABLED"

nginx -t
systemctl enable --now nginx
systemctl restart nginx
systemctl is-active --quiet nginx

curl -fsS "http://127.0.0.1/" >/dev/null || true

touch "$MARK_FILE"
log "==> Nginx provisioning completed successfully"