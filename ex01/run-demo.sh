#!/usr/bin/env bash
# Reproduce the bug with the original file, then run the fixed file and check the connection log.
set -u
cd "$(dirname "$0")"
exec 3>&1  # command echo goes to fd 3 so pipes after run() do not filter it
run() { echo -e "\033[1;33m\$ $*\033[0m" >&3; "$@"; }
wait_log() {  # wait until the backend log contains the given text
  for _ in $(seq 90); do
    docker compose -p storex logs backend 2>/dev/null | grep -q "$1" && return 0
    sleep 1
  done
}

echo "===== 1. File goc: SPRING_DATASOURCE_URL tro vao localhost ====="
run docker compose -p storex -f docker-compose.broken.yml up -d --build --quiet-pull 2>&1 | grep -v -e Building -e '^#' -e '^\s*$'
wait_log "attempt 3/10"
run docker compose -p storex logs backend 2>&1 | grep -E "database" | head -3
run docker compose -p storex exec backend getent hosts localhost postgres
run docker compose -p storex -f docker-compose.broken.yml down

echo
echo "===== 2. File da sua: SPRING_DATASOURCE_URL tro vao service postgres ====="
run docker compose -p storex up -d
wait_log "Connected to database"
run docker compose -p storex logs backend 2>&1 | grep -E "HikariPool|database"
run curl -s localhost:8080/actuator/health; echo
run docker compose -p storex down
