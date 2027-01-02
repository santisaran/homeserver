#!/bin/bash
# Instala los respaldos diarios. Correr con tu usuario (pide sudo para la parte de servicios).
set -euo pipefail
cd "$(dirname "$0")"; [ "$(id -u)" != 0 ] || { echo "correlo sin sudo"; exit 1; }
for c in rclone zstd rsync python3 crontab; do command -v $c >/dev/null || { echo "falta instalar: $c"; exit 1; }; done
mountpoint -q /mnt/discocho || { echo "/mnt/discocho no esta montado"; exit 1; }
install -Dm 700 -t ~/.local/bin respaldo-n100 configurar-respaldo-drive ver-claves-respaldo
mkdir -p /mnt/discocho/respaldos-n100/servicios
if ! crontab -l 2>/dev/null | grep -q respaldo-n100; then
  { crontab -l 2>/dev/null || true; echo "# Respaldo diario (09:15 UTC = 6:15 hora local)"; echo "15 9 * * * $HOME/.local/bin/respaldo-n100 >/dev/null 2>&1"; } | crontab -
fi
rclone listremotes | grep -qx respaldos: || echo "FALTA: conectar Google Drive con ~/.local/bin/configurar-respaldo-drive"
[ -r ~/.config/respaldo-n100.conf ] || echo "FALTA: avisos al celular, poner AVISO=mobile_app_... en ~/.config/respaldo-n100.conf"
sudo ./servicios/instalar.sh
