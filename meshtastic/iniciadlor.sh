#!/usr/bin/env bash
set -euo pipefail

MAC="3C:0F:02:EB:10:7D"
PIN="130982" # Ignorado si el nodo está en modo NO_PIN
COMPOSE_DIR="/home/saran/docker/homeserver/meshtastic"

# 1. Detener el bridge para evitar que compita durante la inicialización
docker compose -f "$COMPOSE_DIR/docker-compose.yml" stop || true

# 2. Asegurar adaptador activo y limpiar conexión colgada (sin borrar el bond si ya funciona)
bluetoothctl power on >/dev/null
bluetoothctl disconnect "$MAC" >/dev/null 2>&1 || true

# 3. Si no está emparejado, escanear, emparejar con agente no interactivo y marcar como trusted
if ! bluetoothctl info "$MAC" | grep -q "Paired: yes"; then
    bluetoothctl remove "$MAC" >/dev/null 2>&1 || true
    timeout 12s bluetoothctl --timeout 10 scan on >/dev/null 2>&1 || true

    {
        echo "agent NoInputNoOutput"
        echo "default-agent"
        echo "pair $MAC"
        sleep 4
        echo "trust $MAC"
        echo "disconnect $MAC"
        echo "quit"
    } | bluetoothctl >/dev/null 2>&1 || true
fi

# 4. Garantizar que BlueZ no retenga el enlace antes de pasar el control a bleak
bluetoothctl trust "$MAC" >/dev/null 2>&1 || true
bluetoothctl disconnect "$MAC" >/dev/null 2>&1 || true
sleep 2

# 5. Arrancar el contenedor del bridge con el enlace libre
docker compose -f "$COMPOSE_DIR/docker-compose.yml" up -d
