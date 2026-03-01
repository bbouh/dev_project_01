#!/usr/bin/env bash
# Optional script (NOT used by current Vagrantfile)
# If you decide to run app01 on Ubuntu instead of CentOS, this installs Tomcat + Java.

set -Eeuo pipefail

LOG_FILE="/var/log/provision-tomcat-ubuntu.log"
exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "[ERROR] $(date -Is) line=$LINENO cmd=$BASH_COMMAND" >&2' ERR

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

export DEBIAN_FRONTEND=noninteractive

log "==> Ubuntu Tomcat provisioning started"
retry 5 apt-get update -y
retry 5 apt-get install -y openjdk-17-jdk tomcat9 tomcat9-admin tomcat9-common curl

systemctl enable --now tomcat9
systemctl is-active --quiet tomcat9

HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/ || true)"
log "Tomcat9 HTTP response code: ${HTTP_CODE}"

log "==> Ubuntu Tomcat provisioning completed successfully"