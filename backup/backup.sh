#!/bin/bash
# =============================================================================
# backup.sh — Backup incremental cifrado a Backblaze B2 con Restic
#
# Qué respalda:
#   - Configs y datos de todos los stacks Docker
#   - Excluye: media (videos/música ya en disco externo), downloads, caché
#
# Dependencias: restic, docker
# Instalar restic: https://restic.readthedocs.io/en/stable/020_installation.html
#   sudo apt install restic   (o descarga el binario)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ─── Cargar variables de entorno ──────────────────────────────────────────────
if [ ! -f "$SCRIPT_DIR/.env" ]; then
    echo "ERROR: $SCRIPT_DIR/.env no existe. Copiá .env.template y completalo." >&2
    exit 1
fi
# shellcheck source=.env
source "$SCRIPT_DIR/.env"

if [[ "${B2_ACCOUNT_ID:-}${B2_ACCOUNT_KEY:-}${B2_BUCKET:-}" == *TU_* || "${B2_BUCKET:-}" == "nombre-de-tu-bucket" ]]; then
    echo "ERROR: $SCRIPT_DIR/.env todavía tiene los valores de ejemplo. Completá las credenciales de B2." >&2
    exit 78
fi

# ─── Variables de Restic/B2 ───────────────────────────────────────────────────
export RESTIC_REPOSITORY="b2:${B2_BUCKET}:homeserver"
export RESTIC_PASSWORD
export B2_ACCOUNT_ID
export B2_ACCOUNT_KEY

LOG_FILE="$SCRIPT_DIR/backup.log"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }

log "═══════════════════════════════════════"
log "Iniciando backup"

# ─── Inicializar repositorio si no existe ─────────────────────────────────────
if ! restic snapshots &>/dev/null; then
    log "Repositorio no encontrado. Inicializando en B2..."
    restic init
fi

# ─── Bases de datos ───────────────────────────────────────────────────────────
# No se detiene immich_postgres: Immich ya genera un dump diario en
# $MEDIA_DISK/immich/upload/backups, y ese dump es lo que se respalda.

# ─── Qué se respalda ──────────────────────────────────────────────────────────
VOLUMES="${DOCKER_VOLUMES_DIR:-/var/lib/docker/volumes}"
PATHS=(
    "$DOCKERS_DIR/hass/homeassistant"
    "$DOCKERS_DIR/hass/mosquitto"
    "$DOCKERS_DIR/hass/nodered"
    "$DOCKERS_DIR/immich/docker-compose.yaml"
    "$DOCKERS_DIR/immich/.env"
    "$MEDIA_DISK/immich/upload/backups"
    "$VOLUMES/paperless_data/_data"
    "$VOLUMES/paperless_media/_data"
    "$DOCKERS_DIR/esphome/conf"
    "$DOCKERS_DIR/jellyfin/config"
    "$DOCKERS_DIR/wg-easy/data"
    "$DOCKERS_DIR/homebox/data"
    "$DOCKERS_DIR/kuma/.data"
    "$DOCKERS_DIR/adguard/conf"
    "$DOCKERS_DIR/musicassistant/data"
    "$DOCKERS_DIR/nginx/nginx/conf"
    "$DOCKERS_DIR/nginx/certbot/conf"
    "$DOCKERS_DIR/transmission/config"
)
# Fotos y videos originales de Immich (unos 700 GB). Immich ya tiene su propio
# backup; poner BACKUP_IMMICH_FOTOS=si en .env para tener una segunda copia acá.
if [ "${BACKUP_IMMICH_FOTOS:-no}" = "si" ]; then
    PATHS+=("$MEDIA_DISK/immich/upload/library" "$MEDIA_DISK/immich/upload/upload" "$MEDIA_DISK/immich/upload/profile")
fi

EXISTING=(); MISSING=0
for p in "${PATHS[@]}"; do
    if [ -e "$p" ]; then EXISTING+=("$p"); else log "  ⚠ No existe, se omite: $p"; MISSING=1; fi
done
[ "${#EXISTING[@]}" -gt 0 ] || { log "ERROR: no hay nada para respaldar"; exit 1; }

# ─── Backup ───────────────────────────────────────────────────────────────────
log "Ejecutando restic backup..."
restic backup --verbose --tag "homeserver" --tag "$(hostname)" \
    --exclude "*.log" --exclude "*.tmp" --exclude "__pycache__" --exclude "*.pyc" \
    "${EXISTING[@]}" 2>&1 | tee -a "$LOG_FILE"

# ─── Política de retención ────────────────────────────────────────────────────
log "Aplicando política de retención..."
restic forget \
    --keep-daily  "${KEEP_DAILY:-7}" \
    --keep-weekly "${KEEP_WEEKLY:-4}" \
    --keep-monthly "${KEEP_MONTHLY:-6}" \
    --prune \
    2>&1 | tee -a "$LOG_FILE"

# ─── Verificación de integridad (una vez por semana, los domingos) ────────────
if [ "$(date +%u)" = "7" ]; then
    log "Domingo: verificando integridad del repositorio..."
    restic check 2>&1 | tee -a "$LOG_FILE"
fi

[ "$MISSING" = 0 ] || log "ATENCIÓN: hubo carpetas que no existen (ver arriba)."
log "Backup completado."
log "═══════════════════════════════════════"
