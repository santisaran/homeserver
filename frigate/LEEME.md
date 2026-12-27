# Frigate: video del portero

Guarda 3 días de video de los momentos en que el Tapo detecta una persona, un vehículo o el timbre. No usa el disco USB.

## 1. Espacio para las grabaciones

Crea un volumen de 25 GB en el NVMe, dentro de lo que quedó libre en `ubuntu-vg`. Es un tope real: aunque se llene, la raíz no se entera, y Frigate borra lo más viejo.

```sh
sudo vgs ubuntu-vg                 # VFree tiene que ser mayor a 25 GB
sudo lvcreate -L 25G -n frigate ubuntu-vg
sudo mkfs.ext4 -m 0 /dev/ubuntu-vg/frigate
sudo mkdir -p /srv/frigate
echo '/dev/ubuntu-vg/frigate /srv/frigate ext4 defaults,nofail 0 2' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload && sudo mount /srv/frigate
df -h /srv/frigate                 # tiene que mostrar unos 25 GB
sudo mkdir /srv/frigate/media
```

Para agrandarlo más adelante: `sudo lvextend -r -L +5G /dev/ubuntu-vg/frigate`.

## 2. Arrancar Frigate

```sh
cd ~/docker/homeserver/frigate
cp .env.template .env && chmod 600 .env    # completar usuarios y contraseñas
docker compose up -d
docker compose logs -f
```

## 3. Conectar Home Assistant

1. En Ajustes > Dispositivos y servicios > Frigate, borrar la entrada vieja (está deshabilitada y apunta a otra dirección) y agregarla de nuevo con la URL `http://172.17.0.1:5000`.
2. Comprobar que exista `camera.portero`. Si quedó con otro nombre, cambiarlo en la automatización.
3. Crear una automatización, elegir "Editar en YAML" y pegar `automatizacion-portero.yaml`.

Los videos se ven en Medios > Frigate, o en https://cams.terispi.duckdns.org desde la red de casa o la VPN.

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
