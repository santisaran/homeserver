#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"; [ "$(id -u)" = 0 ] || { echo "correlo con sudo"; exit 1; }
install -o root -g root -m 755 respaldo-servicios /usr/local/sbin/respaldo-servicios
install -o root -g root -m 644 respaldo-servicios.service respaldo-servicios.timer /etc/systemd/system/
systemctl daemon-reload; systemctl enable --now respaldo-servicios.timer
echo "Haciendo la primera copia, puede tardar un par de minutos..."
systemctl start respaldo-servicios.service && journalctl -u respaldo-servicios -n 4 --no-pager -o cat && echo "LISTO"
