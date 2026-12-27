#!/bin/sh
# Graba el portero sin parar en archivos de 10 minutos y borra lo viejo.
# El video se copia tal cual llega; solo se recodifica el audio, porque el
# formato que manda la cámara no entra en un .mp4.
set -u

: "${RTSP_URL:?Falta RTSP_URL en .env}"
HORAS_VIDEO="${HORAS_VIDEO:-72}"
FOTOS_DIAS="${FOTOS_DIAS:-0}"
SEGMENTO="${SEGMENTO:-600}"

for n in "$HORAS_VIDEO" "$FOTOS_DIAS" "$SEGMENTO"; do
    case "$n" in ''|*[!0-9]*) echo "Valor inválido en .env: '$n'" >&2; exit 1 ;; esac
done
[ "$HORAS_VIDEO" -gt 0 ] || { echo "HORAS_VIDEO tiene que ser mayor que 0" >&2; exit 1; }

# /etc/hostname vive en el disco del sistema. Si /video está en el mismo, el
# disco externo no está montado y grabar llenaría la raíz. Al salir, Docker
# reinicia el contenedor y se vuelve a probar.
if [ "$(stat -c %d /video)" = "$(stat -c %d /etc/hostname)" ]; then
    echo "El disco externo no está montado; reintento en 1 minuto" >&2
    sleep 60
    exit 1
fi

limpiar() {
    while true; do
        find /video -type f -name 'portero_*.mp4' -mmin +$((HORAS_VIDEO * 60)) -delete
        if [ "$FOTOS_DIAS" -gt 0 ]; then
            find /fotos -type f -name '*.jpg' -mmin +$((FOTOS_DIAS * 1440)) -delete
            find /fotos -mindepth 1 -type d -empty -mmin +1440 -delete
        fi
        sleep 600
    done
}
limpiar &

while true; do
    echo "$(date '+%F %T') Grabando"
    # frag_keyframe: si se corta la luz, el archivo a medio grabar igual se puede ver
    ffmpeg -nostdin -hide_banner -loglevel error \
        -rtsp_transport tcp -timeout 15000000 -i "$RTSP_URL" \
        -map 0:v:0 -map '0:a:0?' -c:v copy -c:a aac -b:a 64k \
        -f segment -segment_time "$SEGMENTO" -segment_atclocktime 1 \
        -reset_timestamps 1 -strftime 1 -segment_format mp4 \
        -segment_format_options movflags=+frag_keyframe+empty_moov+default_base_moof \
        '/video/portero_%Y-%m-%d_%H-%M-%S.mp4'
    echo "$(date '+%F %T') Se cortó la conexión; reintento en 5 segundos" >&2
    sleep 5
done
