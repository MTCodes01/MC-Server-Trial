#!/usr/bin/env bash
# =============================================================================
#  setup.sh  –  One-shot idempotent setup & launch for MT's Minecraft Server
#
#  Run this on the Linux host that has Docker + Docker Compose installed.
#  Safe to re-run: existing world data is NEVER deleted or overwritten.
#
#  Usage:
#    chmod +x setup.sh
#    ./setup.sh
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"
DATA_DIR="${SCRIPT_DIR}/data"
BACKUP_DIR="${SCRIPT_DIR}/backups"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

log()  { echo -e "${CYAN}[INFO]${RESET}  $*"; }
ok()   { echo -e "${GREEN}[OK]${RESET}    $*"; }
warn() { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
fail() { echo -e "${RED}[FAIL]${RESET}  $*"; exit 1; }

echo -e "${BOLD}"
echo "╔══════════════════════════════════════════════════╗"
echo "║       MT's Minecraft Server  –  Setup Script     ║"
echo "╚══════════════════════════════════════════════════╝"
echo -e "${RESET}"

# ── 1. Prerequisite checks ────────────────────────────────────────────────────
log "Checking prerequisites..."

command -v docker >/dev/null 2>&1 || fail "Docker is not installed. Install Docker first."
ok "Docker found: $(docker --version)"

# Accept both 'docker compose' (plugin) and 'docker-compose' (standalone)
if docker compose version >/dev/null 2>&1; then
    DC="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
    DC="docker-compose"
else
    fail "Docker Compose not found. Install the Docker Compose plugin."
fi
ok "Docker Compose found: $($DC version)"

# ── 2. Create required directories ───────────────────────────────────────────
log "Creating required directories (idempotent)..."
mkdir -p "${DATA_DIR}"
mkdir -p "${BACKUP_DIR}"
chmod +x "${SCRIPT_DIR}/backup.sh" 2>/dev/null || true
ok "Directories ready: ${DATA_DIR}"
ok "Backup directory : ${BACKUP_DIR}"

# ── 3. World-data idempotency check ───────────────────────────────────────────
if [ -d "${DATA_DIR}/world" ]; then
    warn "Existing world detected at ${DATA_DIR}/world  – it will NOT be touched."
    warn "OVERRIDE_SERVER_PROPERTIES=false ensures server.properties is preserved."
else
    log "No existing world found – a new one will be generated on first start."
fi

# ── 4. Pull latest image ──────────────────────────────────────────────────────
log "Pulling latest itzg/minecraft-server image..."
docker pull itzg/minecraft-server:latest
ok "Image pull complete."

# ── 5. Start / recreate the server ────────────────────────────────────────────
log "Starting server with Docker Compose (detached)..."
cd "${SCRIPT_DIR}"
$DC up -d --remove-orphans
ok "Container started: mc-server"

# ── 6. Wait for healthy status ────────────────────────────────────────────────
log "Waiting for server to become healthy (can take 2-5 min for Paper download + world gen)..."
echo -n "    "
ELAPSED=0
TIMEOUT=360   # 6 minutes max
while true; do
    STATUS=$(docker inspect --format='{{.State.Health.Status}}' mc-server 2>/dev/null || echo "unknown")
    if [ "${STATUS}" = "healthy" ]; then
        echo ""
        ok "Server is HEALTHY!"
        break
    elif [ "${STATUS}" = "unhealthy" ]; then
        echo ""
        fail "Server became UNHEALTHY. Run:  docker logs mc-server"
    fi
    if [ ${ELAPSED} -ge ${TIMEOUT} ]; then
        echo ""
        warn "Timeout waiting for healthy status (${TIMEOUT}s). Server may still be starting."
        warn "Check:  docker logs -f mc-server"
        break
    fi
    echo -n "."
    sleep 5
    ELAPSED=$((ELAPSED + 5))
done

# ── 7. Detect public IP ───────────────────────────────────────────────────────
log "Detecting public IP..."
PUBLIC_IP=$(curl -s --max-time 5 https://api.ipify.org 2>/dev/null \
         || curl -s --max-time 5 https://ifconfig.me 2>/dev/null \
         || echo "UNABLE_TO_DETECT")

# ── 8. Show logs snippet ──────────────────────────────────────────────────────
echo ""
log "Last 20 lines of server log:"
echo "──────────────────────────────────────────────────"
docker logs --tail 20 mc-server 2>&1 || true
echo "──────────────────────────────────────────────────"

# ── 9. Final summary ─────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}${GREEN}"
echo "╔══════════════════════════════════════════════════════════════════════╗"
echo "║                    🎮  SERVER SETUP COMPLETE  🎮                    ║"
echo "╠══════════════════════════════════════════════════════════════════════╣"
printf "║  %-68s ║\n" "Server directory   :  ${SCRIPT_DIR}"
printf "║  %-68s ║\n" "Compose file       :  ${COMPOSE_FILE}"
printf "║  %-68s ║\n" "World data         :  ${DATA_DIR}"
printf "║  %-68s ║\n" "Backup directory   :  ${BACKUP_DIR}"
printf "║  %-68s ║\n" "RCON password      :  R@nd0m#MC\$erver!P@ssw0rd2024Secure"
printf "║  %-68s ║\n" "Connection address :  ${PUBLIC_IP}:25565"
echo "╠══════════════════════════════════════════════════════════════════════╣"
echo "║                     MANAGEMENT COMMANDS                             ║"
echo "╠══════════════════════════════════════════════════════════════════════╣"
printf "║  %-68s ║\n" "View live logs     :  docker logs -f mc-server"
printf "║  %-68s ║\n" "Stop server        :  docker compose stop"
printf "║  %-68s ║\n" "Start server       :  docker compose start"
printf "║  %-68s ║\n" "Restart server     :  docker compose restart"
printf "║  %-68s ║\n" "Attach to console  :  docker attach mc-server  (Ctrl+P Ctrl+Q to detach)"
printf "║  %-68s ║\n" "RCON console       :  docker exec -it mc-server rcon-cli"
printf "║  %-68s ║\n" "OP a player        :  docker exec mc-server rcon-cli op <PlayerName>"
printf "║  %-68s ║\n" "Run backup         :  ./backup.sh"
printf "║  %-68s ║\n" "Container status   :  docker compose ps"
echo "╚══════════════════════════════════════════════════════════════════════╝"
echo -e "${RESET}"
