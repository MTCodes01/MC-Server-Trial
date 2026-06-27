#!/usr/bin/env bash
# =============================================================================
#  backup.sh  –  MT's Minecraft Server World Backup
#
#  Creates a timestamped, compressed archive of the world data.
#  Safe to run while the server is running (uses a brief save-off window).
#
#  Usage:
#    chmod +x backup.sh
#    ./backup.sh                      # manual run
#    # Add to crontab for automation:
#    # 0 4 * * * /path/to/backup.sh  >> /path/to/backup.log 2>&1
# =============================================================================

set -euo pipefail

# ── Configuration ─────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA_DIR="${SCRIPT_DIR}/data"
BACKUP_DIR="${SCRIPT_DIR}/backups"
CONTAINER_NAME="mc-server"
RCON_PASSWORD="R@nd0m#MC\$erver!P@ssw0rd2024Secure"
KEEP_BACKUPS=7          # number of daily backups to retain
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
ARCHIVE_NAME="mc-world-backup_${TIMESTAMP}.tar.gz"

# ── Helpers ───────────────────────────────────────────────────────────────────
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

# ── Pre-flight checks ─────────────────────────────────────────────────────────
if [ ! -d "${DATA_DIR}" ]; then
    log "ERROR: Data directory not found: ${DATA_DIR}"
    exit 1
fi

mkdir -p "${BACKUP_DIR}"

# ── Pause world saves (if server is running) ──────────────────────────────────
SERVER_RUNNING=false
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${CONTAINER_NAME}$"; then
    SERVER_RUNNING=true
    log "Server is running – pausing world auto-save..."
    docker exec "${CONTAINER_NAME}" rcon-cli \
        --password "${RCON_PASSWORD}" \
        "say §e[Backup] World save paused – backup starting..." 2>/dev/null || true
    docker exec "${CONTAINER_NAME}" rcon-cli \
        --password "${RCON_PASSWORD}" \
        "save-off" 2>/dev/null || true
    docker exec "${CONTAINER_NAME}" rcon-cli \
        --password "${RCON_PASSWORD}" \
        "save-all" 2>/dev/null || true
    sleep 3    # give the server a moment to flush writes
fi

# ── Create archive ────────────────────────────────────────────────────────────
log "Creating backup: ${BACKUP_DIR}/${ARCHIVE_NAME}"
tar -czf "${BACKUP_DIR}/${ARCHIVE_NAME}" \
    -C "${SCRIPT_DIR}" \
    --exclude="data/logs" \
    data/

log "Backup complete: $(du -sh "${BACKUP_DIR}/${ARCHIVE_NAME}" | cut -f1)"

# ── Resume world saves ────────────────────────────────────────────────────────
if [ "${SERVER_RUNNING}" = true ]; then
    docker exec "${CONTAINER_NAME}" rcon-cli \
        --password "${RCON_PASSWORD}" \
        "save-on" 2>/dev/null || true
    docker exec "${CONTAINER_NAME}" rcon-cli \
        --password "${RCON_PASSWORD}" \
        "say §a[Backup] World save resumed – backup done!" 2>/dev/null || true
    log "World auto-save resumed."
fi

# ── Prune old backups (keep last N) ───────────────────────────────────────────
log "Pruning old backups (keeping last ${KEEP_BACKUPS})..."
ls -tp "${BACKUP_DIR}"/mc-world-backup_*.tar.gz 2>/dev/null \
    | tail -n +"$((KEEP_BACKUPS + 1))" \
    | xargs -r rm --
REMAINING=$(ls "${BACKUP_DIR}"/mc-world-backup_*.tar.gz 2>/dev/null | wc -l)
log "Backups in ${BACKUP_DIR}: ${REMAINING}"

log "Done."
