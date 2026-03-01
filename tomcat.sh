#!/usr/bin/env bash
set -Eeuo pipefail

LOG_FILE="/var/log/provision-tomcat.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

MARK_DIR="/var/lib/vagrant-provision"
MARK_FILE="$MARK_DIR/tomcat.done"

APP_UPSTREAM_DB_HOST="db01"
APP_UPSTREAM_DB_PORT=3306
APP_UPSTREAM_MC_HOST="mc01"
APP_UPSTREAM_MC_PORT=11211
APP_UPSTREAM_RMQ_HOST="rmq01"
APP_UPSTREAM_RMQ_PORT=5672

TOMCAT_PORT=8080

REPO_URL="https://github.com/hkhcoder/vprofile-project.git"
REPO_DIR="/tmp/vprofile-project"

MAVEN_VERSION="3.9.9"
MAVEN_URL="https://archive.apache.org/dist/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.zip"
MAVEN_HOME="/opt/apache-maven-${MAVEN_VERSION}"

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

wait_for_port(){
  local host="$1" port="$2" timeout="${3:-180}"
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

log "==> Tomcat/App provisioning started"
mkdir -p "$MARK_DIR"

retry 5 dnf -y makecache
pkg_install git wget unzip zip curl rsync
pkg_install java-17-openjdk java-17-openjdk-headless

log "Waiting for dependencies: DB, Memcached, RabbitMQ"
wait_for_port "$APP_UPSTREAM_DB_HOST" "$APP_UPSTREAM_DB_PORT" 240
wait_for_port "$APP_UPSTREAM_MC_HOST" "$APP_UPSTREAM_MC_PORT" 240
wait_for_port "$APP_UPSTREAM_RMQ_HOST" "$APP_UPSTREAM_RMQ_PORT" 240

pkg_install tomcat

JAVA_BIN="$(readlink -f /usr/bin/java)"
JAVA_HOME="${JAVA_BIN%/bin/java}"
TOMCAT_ENV="/etc/tomcat/tomcat.conf"
if [[ -f "$TOMCAT_ENV" ]]; then
  if grep -q '^JAVA_HOME=' "$TOMCAT_ENV"; then
    sed -i "s|^JAVA_HOME=.*|JAVA_HOME=\"${JAVA_HOME}\"|" "$TOMCAT_ENV"
  else
    echo "JAVA_HOME=\"${JAVA_HOME}\"" >> "$TOMCAT_ENV"
  fi
fi

if grep -q '^JAVA_OPTS=' "$TOMCAT_ENV"; then
  sed -i 's|^JAVA_OPTS=".*"|& --add-opens=java.base/java.lang=ALL-UNNAMED --add-opens=java.base/java.lang.invoke=ALL-UNNAMED --add-opens=java.base/java.util=ALL-UNNAMED|' "$TOMCAT_ENV"
else
  echo 'JAVA_OPTS="$JAVA_OPTS --add-opens=java.base/java.lang=ALL-UNNAMED --add-opens=java.base/java.lang.invoke=ALL-UNNAMED --add-opens=java.base/java.util=ALL-UNNAMED"' >> "$TOMCAT_ENV"

systemctl enable --now tomcat
systemctl is-active --quiet tomcat

ensure_firewalld_port "$TOMCAT_PORT"

if command -v getsebool &>/dev/null; then
  for b in httpd_can_network_connect httpd_can_network_connect_db tomcat_can_network_connect tomcat_can_network_connect_db; do
    if getsebool -a 2>/dev/null | awk '{print $1}' | grep -qx "$b"; then
      setsebool -P "$b" 1 || true
    fi
  done
fi

if [[ -f "$MARK_FILE" ]]; then
  log "Marker exists ($MARK_FILE). Skipping build/deploy."
  systemctl restart tomcat
  exit 0
fi

APP_PROPS_SRC="/vagrant/application.properties"
if [[ ! -f "$APP_PROPS_SRC" ]]; then
  log "Missing $APP_PROPS_SRC (shared from host)."
  exit 1
fi

if [[ ! -x "$MAVEN_HOME/bin/mvn" ]]; then
  log "Installing Maven ${MAVEN_VERSION}"
  tmpzip="/tmp/apache-maven-${MAVEN_VERSION}-bin.zip"
  retry 5 wget -qO "$tmpzip" "$MAVEN_URL"
  unzip -q -o "$tmpzip" -d /opt
fi
export PATH="$MAVEN_HOME/bin:$PATH"

if [[ ! -d "$REPO_DIR/.git" ]]; then
  log "Cloning repo into $REPO_DIR"
  retry 5 git clone -b main "$REPO_URL" "$REPO_DIR"
else
  log "Updating repo at $REPO_DIR"
  (cd "$REPO_DIR" && retry 5 git fetch --all --prune && git reset --hard origin/main)
fi

log "Building application artifact (WAR)"
cd "$REPO_DIR"
retry 3 "$MAVEN_HOME/bin/mvn" -q -DskipTests package

WAR_IN="$(ls -1 target/*.war | head -n 1)"
if [[ -z "$WAR_IN" || ! -f "$WAR_IN" ]]; then
  log "WAR not found under target/*.war"
  ls -la target || true
  exit 1
fi
log "Built WAR: $WAR_IN"

WAR_OUT="/tmp/ROOT.war"
TMP_DIR="$(mktemp -d)"
unzip -q "$WAR_IN" -d "$TMP_DIR"
mkdir -p "$TMP_DIR/WEB-INF/classes"
cp -f "$APP_PROPS_SRC" "$TMP_DIR/WEB-INF/classes/application.properties"
(cd "$TMP_DIR" && zip -qr "$WAR_OUT" .)
rm -rf "$TMP_DIR"

WEBAPPS_DIR="/var/lib/tomcat/webapps"
mkdir -p "$WEBAPPS_DIR"

log "Deploying WAR to Tomcat"
systemctl stop tomcat
rm -rf "$WEBAPPS_DIR/ROOT" "$WEBAPPS_DIR/ROOT.war"
cp -f "$WAR_OUT" "$WEBAPPS_DIR/ROOT.war"
chown tomcat:tomcat "$WEBAPPS_DIR/ROOT.war" || true
systemctl start tomcat

log "Waiting for Tomcat to start"
wait_for_port 127.0.0.1 "$TOMCAT_PORT" 180

HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${TOMCAT_PORT}/" || true)"
log "Tomcat HTTP response code: ${HTTP_CODE}"

if [[ "$HTTP_CODE" == "000" ]]; then
  log "Tomcat did not respond over HTTP; showing recent logs"
  journalctl -u tomcat --no-pager -n 200 || true
  exit 1
fi

touch "$MARK_FILE"
log "==> Tomcat/App provisioning completed successfully"