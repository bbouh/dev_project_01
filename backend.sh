#!/usr/bin/env bash
# NOTE:
# - This script is NOT used by the current Vagrantfile (which provisions 1 role per VM).
# - It is kept as an "all-in-one backend" option (DB + Memcached + RabbitMQ) for single-VM testing.
# - For the multi-VM setup, use: mysql.sh + memcache.sh + rabbitmq.sh.

set -Eeuo pipefail

LOG_FILE="/var/log/provision-backend-allinone.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/backend-allinone.done"

DB_NAME="accounts"
DB_USER="admin"
DB_PASS="admin123"
RMQ_USER="test"
RMQ_PASS="test"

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

mysql_exec(){
  if mysql -uroot -e "SELECT 1" &>/dev/null; then
    mysql -uroot "$@"
  else
    mysql -uroot -p"${DB_PASS}" "$@"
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

open_port(){
  local proto="$1" port="$2"
  ensure_firewalld
  firewall-cmd --permanent --add-port="${port}/${proto}" || true
  firewall-cmd --reload || true
}

log "==> Backend all-in-one provisioning started"
mkdir -p "$MARK_DIR"

retry 5 dnf -y makecache
pkg_install epel-release
retry 5 dnf -y makecache

if [[ -f "$MARK_FILE" ]]; then
  log "Marker exists ($MARK_FILE). Ensuring services are running and exiting."
  systemctl start mariadb || true
  systemctl start memcached || true
  systemctl start rabbitmq-server || true
  exit 0
fi

# --- MariaDB ---
pkg_install mariadb-server mariadb git unzip zip
systemctl enable --now mariadb

cat > /etc/my.cnf.d/50-vagrant-bind.cnf <<EOF
[mysqld]
bind-address=0.0.0.0
EOF
systemctl restart mariadb
open_port tcp 3306

# DB & schema
REPO_DIR="/tmp/vprofile-project"
if [[ ! -d "$REPO_DIR/.git" ]]; then
  retry 5 git clone -b main https://github.com/hkhcoder/vprofile-project.git "$REPO_DIR"
else
  (cd "$REPO_DIR" && retry 5 git fetch --all --prune && git reset --hard origin/main)
fi

mysql_exec -e "CREATE DATABASE IF NOT EXISTS ${DB_NAME};"
mysql_exec -e "CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASS}';" || true
mysql_exec -e "GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'%';" || true
mysql_exec -e "FLUSH PRIVILEGES;"
mysql_exec "${DB_NAME}" < "$REPO_DIR/src/main/resources/db_backup.sql"

# --- Memcached ---
pkg_install memcached nc
CONF="/etc/sysconfig/memcached"
if [[ -f "$CONF" ]]; then
  if grep -q '^OPTIONS=' "$CONF"; then
    sed -i 's/^OPTIONS=.*/OPTIONS="-l 0.0.0.0 -U 11111"/' "$CONF"
  else
    echo 'OPTIONS="-l 0.0.0.0 -U 11111"' >> "$CONF"
  fi
fi
systemctl enable --now memcached
open_port tcp 11211
open_port udp 11111

# --- RabbitMQ ---
pkg_install wget
retry 5 dnf -y install centos-release-rabbitmq-38
retry 5 dnf --enablerepo=centos-rabbitmq-38 -y install rabbitmq-server
mkdir -p /etc/rabbitmq
cat > /etc/rabbitmq/rabbitmq.conf <<EOF
loopback_users.none = true
EOF
systemctl enable --now rabbitmq-server
open_port tcp 5672

if rabbitmqctl list_users | awk '{print $1}' | grep -qx "$RMQ_USER"; then
  log "RabbitMQ user '$RMQ_USER' already exists"
else
  rabbitmqctl add_user "$RMQ_USER" "$RMQ_PASS"
fi
rabbitmqctl set_user_tags "$RMQ_USER" administrator || true
rabbitmqctl set_permissions -p / "$RMQ_USER" ".*" ".*" ".*" || true

# --- Checks ---
mysql_exec -e "SHOW DATABASES LIKE '${DB_NAME}';" | grep -q "${DB_NAME}"
echo stats | nc -w2 127.0.0.1 11211 | grep -qi STAT
rabbitmqctl status >/dev/null

touch "$MARK_FILE"
log "==> Backend all-in-one provisioning completed successfully"