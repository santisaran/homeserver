#!/bin/bash
# =============================================================================
# setup.sh — Script de arranque inicial del servidor doméstico
#
# Ejecutar UNA VEZ después de una instalación limpia.
# Requiere Docker instalado.
# =============================================================================

set -e

DOCKERS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEDIA_DISK="/mnt/discocho"

echo "=== [1/6] Creando red Docker compartida para nginx (proxy_net) ==="
docker network create proxy_net 2>/dev/null && echo "  ✓ proxy_net creada" \
  || echo "  ⚠ proxy_net ya existe, continuando..."

echo ""
echo "=== [2/6] Verificando disco externo ==="
if mountpoint -q "$MEDIA_DISK"; then
    echo "  ✓ $MEDIA_DISK está montado"
else
    echo "  ✗ ATENCIÓN: $MEDIA_DISK no está montado."
    echo "    Jellyfin, Music Assistant, Syncthing, Paperless y Nextcloud lo necesitan."
    echo "    Agrega la entrada en /etc/fstab antes de continuar."
fi

echo ""
echo "=== [3/6] Verificando grupos de renderizado (necesario para Immich/Jellyfin) ==="
RENDER_GID=$(getent group render | cut -d: -f3)
VIDEO_GID=$(getent group video | cut -d: -f3)
echo "  Grupo 'render': ${RENDER_GID:-NO EXISTE}"
echo "  Grupo 'video':  ${VIDEO_GID:-NO EXISTE}"
echo "  → Actualiza estos valores en immich/docker-compose.yaml si difieren."

echo ""
echo "=== [4/6] Preparando archivos de entorno (.env) ==="

for template_file in $(find "$DOCKERS_DIR" -name "*.env.template"); do
    target="${template_file%.template}"
    if [ ! -f "$target" ]; then
        cp "$template_file" "$target"
        echo "  ✓ Creado: $target — EDITAR con tus datos antes de levantar el stack"
    else
        echo "  - $(basename $target) ya existe, no sobreescribiendo"
    fi
done

# Certbot duckdns.ini
DUCKDNS_TEMPLATE="$DOCKERS_DIR/nginx/certbot/duckdns.ini.template"
DUCKDNS_TARGET="$DOCKERS_DIR/nginx/certbot/duckdns.ini"
if [ ! -f "$DUCKDNS_TARGET" ]; then
    cp "$DUCKDNS_TEMPLATE" "$DUCKDNS_TARGET"
    chmod 600 "$DUCKDNS_TARGET"
    echo "  ✓ Creado: $DUCKDNS_TARGET — AGREGAR tu token DuckDNS"
fi

echo ""
echo "=== [5/6] Orden recomendada para levantar los stacks ==="
cat << 'EOF'

  1. nginx          → primero, establece el proxy reverso + certbot
  2. dockge         → gestor de stacks (UI en http://localhost:5001)
  ─── HomeAuto ───
  3. hass           → Home Assistant + Z2M + MQTT + Node-RED + OTBR
  ─── Media ──────
  4. jellyfin       → servidor de medios
  5. musicassistant → música
  ─── Fotos ──────
  6. syncthing      → sincronización de fotos desde celulares
  7. immich         → galería de fotos (levantar DESPUÉS de syncthing)
  ─── Documentos ─
  8. paperless      → gestión de documentos
  ─── Red ────────
  9. wg-easy        → VPN WireGuard
  ─── Extras ─────
  10. flame         → dashboard de inicio
  11. homebox       → inventario doméstico
  12. transmission  → cliente torrent
  13. minecraft     → servidor Minecraft

  Levanta cada stack con: cd <nombre> && docker compose up -d

EOF

echo "  Cuando todos estén arriba, obtener el certificado SSL con:"
echo ""
echo "    cd nginx"
echo "    docker compose run --rm certbot certonly \\"
echo "      --authenticator dns-duckdns \\"
echo "      --dns-duckdns-credentials /etc/letsencrypt/duckdns.ini \\"
echo "      --dns-duckdns-propagation-seconds 60 \\"
echo "      -d TU_DOMINIO \\"
echo "      -d '*.TU_DOMINIO'"
echo ""
echo "  TU_DOMINIO es el mismo valor de DOMINIO en los .env de nginx, hass, wg-easy y paperless."
echo "  nginx necesita ese certificado para arrancar: si es la primera vez, obtenelo antes de levantarlo."
echo ""

echo "=== [6/6] Respaldos ==="
echo "  Instalar:  $DOCKERS_DIR/backup/instalar.sh"
echo "  Recuperar: ver $DOCKERS_DIR/backup/RECUPERAR.md"
echo ""
echo "=== Setup completo. Revisa los .env antes de levantar los stacks. ==="
