# Frigate: video del portero

Graba el portero todo el tiempo y guarda 2 días de video. Los momentos en que el Tapo detecta una persona, un vehículo o el timbre quedan marcados como eventos y se guardan 3 días. No usa el disco USB.

En HD ocupa entre 1,1 y 1,6 GB por hora: 48 horas son unos 65 GB.

## 1. Espacio para las grabaciones

Reserva un archivo de 75 GB en el NVMe, con su propio sistema de archivos adentro. Es un tope real: Frigate no puede ocupar más que eso, y cuando se llena borra lo más viejo. Los 75 GB se descuentan de la raíz desde el primer momento.

```sh
df -h /                            # tienen que quedar cómodos más de 75 GB libres
sudo fallocate -l 75G /srv/frigate.img
sudo chmod 600 /srv/frigate.img
sudo mkfs.ext4 -F -m 0 -E nodiscard /srv/frigate.img
sudo mkdir -p /srv/frigate
echo '/srv/frigate.img /srv/frigate ext4 loop,nofail,X-fstrim.notrim 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload && sudo mount /srv/frigate
findmnt /srv/frigate && sudo mkdir /srv/frigate/media
```

Si `findmnt` no muestra nada, el montaje falló: no sigas ni crees `media` a mano. Esa carpeta existe solo adentro del archivo, y así Frigate no arranca si falta el montaje, en vez de escribir en la raíz.

`nodiscard` y `X-fstrim.notrim` evitan que el espacio reservado se devuelva a la raíz.

Para agrandarlo más adelante, con Frigate detenido:

```sh
sudo umount /srv/frigate
sudo fallocate -l 100G /srv/frigate.img
sudo e2fsck -f /srv/frigate.img && sudo resize2fs /srv/frigate.img
sudo mount /srv/frigate
```

## 2. Arrancar Frigate

```sh
cd ~/docker/homeserver/frigate
cp .env.template .env && chmod 600 .env    # completar usuarios y contraseñas
docker compose up -d
docker compose logs -f
```

## 3. Conectar Home Assistant

1. En Ajustes > Dispositivos y servicios > Frigate, borrar la entrada vieja (está deshabilitada y apunta a otra dirección) y agregarla de nuevo con la URL `http://172.17.0.1:5000`, sin usuario ni contraseña.
2. Apagar "Precargar transmisión" en `camera.d130_mainstream` y usar `camera.portero` en los paneles: el Tapo admite una sola conexión HD y, si la toma Home Assistant, Frigate no puede grabar.
3. Comprobar que exista `camera.portero`. Si quedó con otro nombre, cambiarlo en la automatización.
4. Crear una automatización, elegir "Editar en YAML" y pegar `automatizacion-portero.yaml`.

Los videos se ven en Medios > Frigate, o en https://cams.ejemplo.duckdns.org desde la red de casa o la VPN.

## Limpieza de fotos

Reemplazo para el comando roto, en `configuration.yaml` de Home Assistant:

```yaml
shell_command:
  cleanup_old_snapshots: "find /media/snapshots -type f -name '*.jpg' -mmin +4320 -exec rm -f {} +"
```

Borra las fotos de más de 3 días. Home Assistant corta los comandos a los 60 segundos, así que la primera vez conviene correrlo a mano:

```sh
docker exec homeassistant find /media/snapshots -type f -name '*.jpg' -mmin +4320 -exec rm -f {} +
```

Después, reiniciar Home Assistant y volver a prender la automatización "Fotos timbre - Limpieza de snapshots antiguos".

## Agregar otra cámara

Sumar sus dos streams en `go2rtc` y su bloque en `cameras` de `config/config.yml`, y duplicar la automatización con sus sensores.
