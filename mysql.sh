#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/provision-mysql.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

DATABASE_NAME="accounts"
APP_DB_USER="admin"
APP_DB_PASS="admin123"

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/mysql.done"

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
  else
    log "Packages already installed: ${pkgs[*]}"
  fi
}

mysql_exec(){
  # MariaDB on CentOS often uses unix_socket auth for root (no password).
  # Try passwordless first, then password.
  if mysql -uroot -e "SELECT 1" &>/dev/null; then
    mysql -uroot "$@"
  else
    mysql -uroot -p"${APP_DB_PASS}" "$@"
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

log "==> MySQL/MariaDB provisioning started"

mkdir -p "$MARK_DIR"

# Base repo metadata
retry 5 dnf -y makecache

# Install packages
pkg_install epel-release
retry 5 dnf -y makecache
pkg_install mariadb-server mariadb git unzip zip

# Start DB
systemctl enable --now mariadb
systemctl is-active --quiet mariadb

# Bind on all interfaces so app01 can connect
MY_CNF_D="/etc/my.cnf.d"
mkdir -p "$MY_CNF_D"
cat > "$MY_CNF_D/50-vagrant-bind.cnf" <<EOF
[mysqld]
bind-address=0.0.0.0
EOF
systemctl restart mariadb

# Firewall: allow 3306
ensure_firewalld_port 3306

# Idempotent DB setup (skip heavy steps if already done)
if [[ -f "$MARK_FILE" ]]; then
  log "Marker exists ($MARK_FILE). Skipping DB import/user creation."
  exit 0
fi

# Create DB and user (idempotent)
log "Configuring database/users"
mysql_exec -e "CREATE DATABASE IF NOT EXISTS ${DATABASE_NAME};"

mysql_exec -e "CREATE USER IF NOT EXISTS '${APP_DB_USER}'@'localhost' IDENTIFIED BY '${APP_DB_PASS}';" || true
mysql_exec -e "CREATE USER IF NOT EXISTS '${APP_DB_USER}'@'%' IDENTIFIED BY '${APP_DB_PASS}';" || true
mysql_exec -e "GRANT ALL PRIVILEGES ON ${DATABASE_NAME}.* TO '${APP_DB_USER}'@'localhost';" || true
mysql_exec -e "GRANT ALL PRIVILEGES ON ${DATABASE_NAME}.* TO '${APP_DB_USER}'@'%';" || true
mysql_exec -e "FLUSH PRIVILEGES;"

# Fetch schema dump (repo) if needed
REPO_DIR="/tmp/vprofile-project"
if [[ ! -d "$REPO_DIR/.git" ]]; then
  log "Cloning vprofile-project into $REPO_DIR"
  retry 5 git clone -b main https://github.com/hkhcoder/vprofile-project.git "$REPO_DIR"
else
  log "Updating existing repo at $REPO_DIR"
  (cd "$REPO_DIR" && retry 5 git fetch --all --prune && git reset --hard origin/main)
fi

DUMP_FILE="$REPO_DIR/src/main/resources/db_backup.sql"
if [[ ! -f "$DUMP_FILE" ]]; then
  log "DB dump not found at $DUMP_FILE"
  exit 1
fi

log "Importing DB dump into ${DATABASE_NAME}"
mysql_exec "${DATABASE_NAME}" < "$DUMP_FILE"

# Post checks
log "Running DB health checks"
mysql_exec -e "SHOW DATABASES LIKE '${DATABASE_NAME}';" | grep -q "${DATABASE_NAME}"
mysql_exec -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DATABASE_NAME}';"

touch "$MARK_FILE"
log "==> MySQL/MariaDB provisioning completed successfully"