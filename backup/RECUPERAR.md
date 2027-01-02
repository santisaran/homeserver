# Respaldos: qué se guarda y cómo recuperarlo

## Qué se guarda

Todos los días, en `/mnt/discocho/respaldos-n100` y cifrado en Google Drive (carpeta `Respaldos-N100`):

| Qué | Cuándo | Cuánto se conserva |
|---|---|---|
| **Servicios**: esta carpeta con sus `.env` y datos, más los volúmenes de Paperless y `/etc/fstab` | 6:00 | 7 días + 4 domingos |
| **Jellyfin**: base, configuración, plugins, carátulas | 6:15 | 7 días + 4 domingos |
| **Home Assistant**: los backups automáticos que hace él mismo | 6:15 | los últimos 7 |

En Drive, el Jellyfin diario va sin carátulas (`config/metadata`). Los domingos sube además uno completo y quedan los 2 últimos.

Horarios en hora local (UTC-3); el servidor funciona en UTC.

**No está incluido:** fotos y base de datos de Immich, videos de Jellyfin, grabaciones de Frigate, `~/notificadores`, `~/hass_media` y la bóveda de `claves`.

## Qué hay que tener guardado fuera del servidor

- `password` y `password2` del cifrado de Drive. **Sin las dos, lo de Drive no se puede abrir.** Para verlas mientras el servidor funciona: `~/.local/bin/ver-claves-respaldo`.
- La clave de cifrado de los backups de Home Assistant (kit de emergencia).
- El acceso a la cuenta de Google.

Los archivos del disco externo **no** están cifrados, salvo los de Home Assistant.

## Qué está probado

| Parte | Estado |
|---|---|
| Jellyfin, levantado desde una copia | Probado el 2027-01-01 |
| Bajar y descifrar desde Drive | Probado el 2027-01-01 |
| Conectar Drive con `--recuperar` y el plan B | Probado el 2027-01-02 |
| Servicios: copia, subida a Drive y contenido del archivo | Probado el 2027-01-02 |
| Servicios: levantarlos desde la copia | **Sin probar** |
| Home Assistant, restaurar en una máquina nueva | **Sin probar** |

## Empezar de cero en otra máquina

Conviene usar el mismo usuario (`saran`, uid 1000), porque las rutas y los permisos lo suponen.

### 1. Base

Instalar Docker con Compose, `rclone`, `zstd`, `rsync`, `git` y `python3`. Montar el disco externo en `/mnt/discocho`.

### 2. Traer los respaldos

**Si el disco externo está sano**, ya están en `/mnt/discocho/respaldos-n100`. Es lo más rápido:

```bash
R=/mnt/discocho/respaldos-n100
```

**Si no, desde Google Drive:**

```bash
git clone https://github.com/santisaran/homeserver.git ~/homeserver-repo
~/homeserver-repo/backup/configurar-respaldo-drive --recuperar
R=~/recuperado
rclone copy -P respaldos: $R
```

Pide el ID y el secreto del cliente de Google, y después las dos claves. Tiene que ser **el mismo cliente** (Google Cloud, proyecto de los respaldos): el permiso solo deja ver archivos subidos por esa misma app. Si el secreto se perdió, se le agrega uno nuevo a ese cliente. Si se entra por SSH, conectarse con `ssh -L 53682:localhost:53682 ...` para autorizar desde el navegador.

**Plan B, sin cliente de Google:** bajar la carpeta `Respaldos-N100` desde la web de Drive, sin renombrar nada, y descifrarla en la máquina:

```bash
rclone config      # nuevo remoto "manual", tipo crypt, remote = /ruta/a/Respaldos-N100, con las dos claves
rclone copy -P manual: ~/recuperado
```

### 3. Servicios (levantarlos, sin probar)

Va primero, porque trae los `.env` que necesitan los demás. Elegir la fecha:

```bash
mkdir -p ~/docker
sudo mkdir /var/tmp/rec
sudo tar --zstd --numeric-owner -xpf $R/servicios/servicios-AAAA-MM-DD.tar.zst -C /var/tmp/rec
sudo rsync -a /var/tmp/rec/homeserver/ ~/docker/homeserver/
cat /var/tmp/rec/fstab     # referencia para montar los discos; no copiarlo tal cual
```

Trae también el `.git`, así que queda como repositorio. Paperless guarda en volúmenes de Docker:

```bash
cd ~/docker/homeserver/paperless && docker compose create
sudo rsync -a /var/tmp/rec/volumenes/paperless_data/  /var/lib/docker/volumes/paperless_data/
sudo rsync -a /var/tmp/rec/volumenes/paperless_media/ /var/lib/docker/volumes/paperless_media/
```

Crear la red compartida y levantar cada servicio, empezando por nginx:

```bash
docker network create proxy_net
cd ~/docker/homeserver/nginx && docker compose up -d
```

Al final, borrar `/var/tmp/rec`: tiene contraseñas sin cifrar.

### 4. Jellyfin

Desde el externo:

```bash
mkdir -p ~/docker/homeserver/jellyfin/{config,cache}
rsync -a $R/jellyfin/AAAA-MM-DD/config/ ~/docker/homeserver/jellyfin/config/
```

Desde Drive, primero el completo y encima el diario más nuevo:

```bash
cd ~/docker/homeserver/jellyfin && mkdir -p cache
tar --zstd -xf $R/jellyfin-completo/jellyfin-completo-AAAA-MM-DD.tar.zst
tar --zstd -xf $R/jellyfin/jellyfin-AAAA-MM-DD.tar.zst
```

Y levantarlo: `docker compose up -d`.

### 5. Home Assistant (sin probar)

1. En `hass/docker-compose.yaml`, comentar por ahora la línea que monta `google_key.json`: el archivo todavía no existe y Docker crearía una carpeta con ese nombre.
2. `cd ~/docker/homeserver/hass && docker compose up -d homeassistant`
3. Entrar a `http://IP:8123`, elegir **restaurar desde una copia de seguridad**, subir el `.tar` más nuevo de `$R/homeassistant` y poner la clave de cifrado.
4. Descomentar la línea y correr `docker compose up -d`.

### 6. Volver a activar los respaldos

```bash
echo 'AVISO=mobile_app_NOMBRE' > ~/.config/respaldo-n100.conf   # servicio notify del celular
~/docker/homeserver/backup/instalar.sh
```

Los avisos al celular necesitan además `HOMEASSISTANT_TOKEN` en la bóveda `claves`, que no está en este repo. Sin eso los respaldos andan igual, pero no avisan si fallan. Probar con `~/.local/bin/respaldo-n100 --probar-aviso`.

## Recuperar una sola cosa

Frenar el servicio, guardar lo actual con otro nombre, copiar y volver a levantar. Por ejemplo, Jellyfin:

```bash
cd ~/docker/homeserver/jellyfin && docker compose stop
mv config config.viejo
rsync -a /mnt/discocho/respaldos-n100/jellyfin/AAAA-MM-DD/config/ config/
docker compose start
```

De los servicios se puede sacar una sola carpeta:

```bash
sudo tar --zstd --numeric-owner -xpf servicios-AAAA-MM-DD.tar.zst -C DESTINO ./homeserver/esphome
```

## Controlar que anden

- `/mnt/discocho/respaldos-n100/ultimo-ok`: fecha del último respaldo bueno.
- `/mnt/discocho/respaldos-n100/respaldo.log`: registro.
- `systemctl list-timers respaldo-servicios.timer` y `crontab -l`.

El aviso sale de Home Assistant en el mismo servidor: si está apagado, no llega nada.
