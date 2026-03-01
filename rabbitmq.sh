#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/provision-rabbitmq.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/rabbitmq.done"

RMQ_USER="test"
RMQ_PASS="test"
RMQ_PORT=5672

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

ensure_firewalld_port(){
  local port="$1"
  if ! systemctl is-enabled --quiet firewalld 2>/dev/null; then
    pkg_install firewalld
    systemctl enable --now firewalld
  else
    systemctl start firewalld || true
  fi
  firewall-cmd --permanent --add-port="${port}/tcp" || true
  firewall-cmd --reload || true
}

wait_for_service(){
  local timeout="${1:-120}"
  local end=$((SECONDS+timeout))
  while (( SECONDS < end )); do
    if rabbitmq-diagnostics -q ping &>/dev/null; then
      return 0
    fi
    sleep 2
  done
  return 1
}

log "==> RabbitMQ provisioning started"
mkdir -p "$MARK_DIR"

retry 5 dnf -y makecache
pkg_install epel-release
retry 5 dnf -y makecache

pkg_install wget
retry 5 dnf -y install centos-release-rabbitmq-38
retry 5 dnf --enablerepo=centos-rabbitmq-38 -y install rabbitmq-server

mkdir -p /etc/rabbitmq
cat > /etc/rabbitmq/rabbitmq.conf <<EOF
# Allow remote connections
loopback_users.none = true
EOF

systemctl enable --now rabbitmq-server
systemctl restart rabbitmq-server

if ! wait_for_service 180; then
  log "RabbitMQ failed to become ready"
  journalctl -u rabbitmq-server --no-pager -n 200 || true
  exit 1
fi

ensure_firewalld_port "$RMQ_PORT"

if rabbitmqctl list_users | awk '{print $1}' | grep -qx "$RMQ_USER"; then
  log "User '$RMQ_USER' already exists"
else
  log "Creating user '$RMQ_USER'"
  rabbitmqctl add_user "$RMQ_USER" "$RMQ_PASS"
fi

rabbitmqctl set_user_tags "$RMQ_USER" administrator || true
rabbitmqctl set_permissions -p / "$RMQ_USER" ".*" ".*" ".*" || true

rabbitmqctl status >/dev/null

touch "$MARK_FILE"
log "==> RabbitMQ provisioning completed successfully"