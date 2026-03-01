#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/provision-memcache.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/memcache.done"

MEMCACHED_TCP_PORT=11211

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

pkg_install(){
  local pkgs=("$@")
  local missing=()
  for p in "${pkgs[@]}"; do
    rpm -q "$p" &>/dev/null || missing+=("$p")
  done
  if ((${#missing[@]})); then
    log "Installing: ${missing[*]}"
    retry 5 dnf -y install "${missing[@]}"
  fi
}

ensure_firewalld(){
  if ! systemctl is-enabled --quiet firewalld 2>/dev/null; then
    pkg_install firewalld
    systemctl enable --now firewalld
  else
    systemctl start firewalld || true
  fi
}

log "==> Memcached provisioning started"
mkdir -p "$MARK_DIR"

retry 5 dnf -y makecache
pkg_install epel-release
retry 5 dnf -y makecache
pkg_install memcached nc iproute policycoreutils

CONF="/etc/sysconfig/memcached"
if [[ -f "$CONF" ]]; then
  log "Configuring $CONF"
  if grep -q '^OPTIONS=' "$CONF"; then
    sed -i "s/^OPTIONS=.*/OPTIONS=\"-l 0.0.0.0\"/" "$CONF"
  else
    echo 'OPTIONS="-l 0.0.0.0"' >> "$CONF"
  fi
else
  log "WARN: $CONF not found; relying on defaults"
fi

if command -v getsebool &>/dev/null; then
  log "Configuring SELinux for memcached"
  setsebool -P memcached_bind 1 || setenforce 0 || true
fi

systemctl enable --now memcached
sleep 2
systemctl restart memcached || true

ensure_firewalld
firewall-cmd --permanent --add-port="${MEMCACHED_TCP_PORT}/tcp" || true
firewall-cmd --reload || true

log "Verifying memcached is listening"
# ss -lntp | grep -q ":${MEMCACHED_TCP_PORT}"

echo "stats" | nc -w 2 127.0.0.1 "${MEMCACHED_TCP_PORT}" | grep -qi "STAT" || {
  log "Memcached did not respond to stats"
  exit 1
}

touch "$MARK_FILE"
log "==> Memcached provisioning completed successfully"