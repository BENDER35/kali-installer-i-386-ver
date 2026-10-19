# Kali-Installer Build-Script

_Generador de imágenes ISO del instalador de Kali Linux, mediante `simple-cdd` (con `debian-cd`)._

Estos son los mismos [scripts de compilación](https://gitlab.com/kalilinux/build-scripts) que el [equipo de Kali](https://www.kali.org/) usa para generar las imágenes oficiales de Kali Linux, disponibles en [kali.org/get-kali/](https://www.kali.org/get-kali/).

Estas imágenes permiten instalar Kali con distintas personalizaciones durante el proceso de instalación, desde CD/DVD/Blu-ray/USB/tarjeta SD. Para poder hacer un arranque en vivo (probar Kali sin alterar ningún sistema operativo existente), véase [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live):
- [kali-installer](https://gitlab.com/kalilinux/build-scripts/kali-installer) usa [Simple-CDD](https://wiki.debian.org/Simple-CDD) _(que es un envoltorio de [debian-cd](https://wiki.debian.org/debian-cd))_
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live) usa [live-build](https://live-team.pages.debian.net/live-manual/html/live-manual/index.en.html)

_¡Compila [tu propio Kali](https://www.kali.org/docs/introduction/kali-linux-image-overview/) hoy mismo!_

> **Notas sobre este fork**
>
> Este repositorio es un fork que conserva el **soporte de i386 (32 bits)** que el
> proyecto upstream de Kali eliminó (`2e3b683 - Drop last remnants i386 support`).
> El resto se mantiene alineado con upstream.
>
> Este fork además añade soporte de primera clase para anfitriones **Ubuntu** y
> **Debian**, de modo que el instalador se puede compilar sin estar sobre Kali. Véase
> [Compilar desde el anfitrión (Debian / Ubuntu)](#compilar-desde-el-anfitrión-debian--ubuntu).
>
> - Inglés: [`README.md`](./README.md)
> - Guía técnica: [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) / [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md)

## Requisitos previos

_Recomendamos compilar en un anfitrión Linux que coincida con la arquitectura deseada._

Hay varias formas de preparar el uso de los scripts de compilación de kali-installer:

- `build.sh` - [Compilar directamente en tu máquina](#compilar-desde-el-anfitrión-kali)
- `build-in-container.sh` - [Compilar dentro de un contenedor](#compilar-desde-dentro-de-un-contenedor) _(como Docker o Podman)_ <!-- Debería funcionar con otras alternativas, pero no están probadas -->

Para que `build.sh` funcione, **requiere acceso de superusuario** (por ejemplo, sudo o un contenedor con root). No obstante, KVM no es necesario.

### Sistemas anfitriones soportados

| Anfitrión                                   | Estado                       | Notas                                                                                                    |
| ------------------------------------------- | ---------------------------- | -------------------------------------------------------------------------------------------------------- |
| Kali Linux                                  | Soportado (nativo)           | Kali empaqueta todo lo necesario.                                                                        |
| Debian 11/12/13 (`bookworm`/`trixie`/...)   | Soportado                    | Necesita `debian-cd`, `simple-cdd` y `kali-archive-keyring` de Kali (usar `--install-deps`).             |
| Ubuntu 22.04 / 24.04 / 26.04+               | Soportado (probado 26.04)    | Necesita `debian-cd`, `simple-cdd` y `kali-archive-keyring` de Kali (usar `--install-deps`).             |
| Otras distribuciones derivadas de Debian     | Mejor esfuerzo               | Cualquier sistema con `ID_LIKE=debian` en `/etc/os-release`; usar `--install-deps`.                     |

`--install-deps` también resuelve el problema de instalaciones de Python de terceros
(Homebrew, pyenv, conda, ...) que ocultan el `python3` del sistema y rompen
`build-simple-cdd` con `ModuleNotFoundError: No module named 'simple_cdd'`.

El script también se adapta a un `xorriso` compilado **sin** Jigdo Template Extraction
(`libjte`), como el de Ubuntu. En ese caso elimina de forma transparente la opción
`-checksum_algorithm_iso` de `debian-cd`, de modo que la ISO se genera con normalidad
(sólo se omiten las sumas de verificación extra opcionales). Véase la [guía técnica](./docs/GUIA-TECNICA.md#36-compatibilidad-con-xorriso-jigdo-template-extraction).

### Mirrors y el componente `debian-installer`

El script obtiene **tanto** el pool de paquetes como las imágenes `debian-installer`
(d-i) de `BUILD_MIRROR` (por defecto `http://http.kali.org/kali`). Todos los mirrors
estándar de Kali incluyen `debian-installer` para `amd64`, `arm64` y `armhf`, así que
el valor por defecto funciona directamente para esas arquitecturas.

`i386` es distinto: Kali abandonó las imágenes de instalador i386 en 2024.4, por lo que
**ningún mirror público de Kali ofrece actualmente `installer-i386`** (comprobado en
`http.kali.org`, `old.kali.org` y `archive.kali.org`, para las versiones 2023.4 … 2024.3
y para `kali-rolling`/`kali-dev`/`kali-last-snapshot`). El script lo detecta desde el
principio y falla con un mensaje claro en vez de descargar ~1 GB primero. Para compilar
un netinst i386 debes apuntar `--mirror` / `BUILD_MIRROR` a un mirror o archivo local
que todavía contenga `dists/<rama>/main/installer-i386/current/images/`.

- - -

Primero instala git y asegúrate de clonar el repositorio localmente:

```console
$ sudo apt-get install --no-install-recommends \
    git ca-certificates
$ git clone https://gitlab.com/essential_repos/kali-installer-i-386-ver.git
$ cd ./kali-installer-i-386-ver/
```

### Compilar desde el anfitrión (Kali)

Para compilar directamente en tu máquina con `build.sh`, instala las dependencias de compilación:

```console
$ sudo apt-get install --no-install-recommends \
    simple-cdd debian-cd \
    cpio \
    mtools \
    dosfstools \
    xorriso
```

- - -

Ahora puedes usar `./build.sh`, que generará una ISO del instalador de Kali directamente en tu máquina.

### Compilar desde el anfitrión (Debian / Ubuntu)

La forma más sencilla es dejar que el script instale todo lo necesario. Usará `apt`
para los paquetes de la distribución y descargará `debian-cd`, `simple-cdd` y
`kali-archive-keyring` (los parcheados por Kali) directamente del mirror de Kali:

```console
$ sudo ./build.sh --install-deps --variant netinst
```

Si prefieres hacerlo a mano, instala primero las dependencias base y luego los paquetes de Kali:

```console
$ sudo apt-get install --no-install-recommends \
    ca-certificates wget gzip \
    cpio mtools dosfstools xorriso reprepro
$ sudo apt-get install --no-install-recommends \
    ./kali-archive-keyring_*.deb \
    ./simple-cdd_*.deb \
    ./debian-cd_*.deb
```

Descarga esos tres `.deb` del [pool de Kali](https://http.kali.org/kali/pool/)
(o deja que `--install-deps` lo haga, que además verifica sus sumas SHA256).

_NOTA: El `debian-cd` propio de Debian/Ubuntu **no** contiene la configuración
`data/kali-rolling` de Kali, y su `simple-cdd` puede ser anterior a `0.6.10`. El script
detecta ambos casos al arrancar y muestra un mensaje de error claro._

- - -

Ahora puedes seguir [Compilar desde el anfitrión (Kali)](#compilar-desde-el-anfitrión-kali) para instalar las dependencias de compilación.

### Compilar desde dentro de un contenedor

_Omitimos la instalación y configuración del software de contenedores._

Si prefieres compilar dentro de un contenedor, necesitarás instalar y configurar `docker` o `podman` en tu máquina.

- `docker` requiere que el usuario pertenezca al grupo de Docker, o usar la cuenta root (por ejemplo, `$ sudo ./build-in-container.sh`).
- `podman` se ha probado con root (por ejemplo, `$ sudo ./build-in-container.sh`); sin embargo, el modo rootless no está soportado por ahora.

- - -

`build-in-container.sh` es un envoltorio sobre `build.sh`. Detecta qué motor de contenedores compatible con OCI usar, se encarga de crear la [imagen del contenedor](./Dockerfile) si no existe y luego arranca el contenedor para realizar la compilación desde dentro.

Tienes tres formas de proporcionar la imagen del contenedor:

```console
$ # Opción #1 - Compilación automatizada (recomendada)
$ ./build-in-container.sh
$ ./build-in-container.sh --force   # Si necesitas reconstruir la imagen desde cero
$
$
$
$ # Opción #2 - Compilación manual
$ docker build -t kali-build/kali-installer .
$ # ...O...
$ podman build -t kali-build/kali-installer .
$
$
$
$ # Opción #3 - Usar la imagen pregenerada
$ docker pull registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest
$ docker tag registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest kali-build/kali-installer
$ # ...O...
$ podman pull registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest
$ podman tag registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest kali-build/kali-installer
$
$ # ...y luego apunta la compilación a ella:
$ ./build-in-container.sh                                                                           # Compilada localmente (automática o manual)
$ IMAGE=registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest ./build-in-container.sh   # Pregenerada
```

- - -

Si tienes `docker` y `podman` instalados, `build-in-container.sh` usará `podman` por defecto. Para cambiarlo, antepón `CONTAINER=docker` a `./build-in-container.sh`:

```console
$ CONTAINER=docker ./build-in-container.sh [...]
```

- - -

Ahora puedes usar `./build-in-container.sh` (en lugar de `./build.sh`) para compilar una imagen.

## Ayuda

```console
$ ./build.sh --help
Usage: build.sh [OPTIONS]

Build a Kali Linux Installer image.

Build options:
  -a, --arch ARCH              Build an image for this architecture (default: amd64)
                               Supported: amd64 arm64 armhf i386
  -b, --branch BRANCH          Kali branch used to build the image (default: kali-rolling)
                               Supported: kali-rolling kali-dev kali-last-snapshot
  -i, --install-deps           Install missing build dependencies (Debian/Ubuntu, needs sudo/root)
  -k, --keep                   Keep intermediary build artifacts
  -m, --mirror URL             Mirror used to build the image (default: http://http.kali.org/kali)
  -o, --output DIR             Output directory (default: /home/kali/kali-installer/output)
  -v, --variant VARIANT        Variant of image to build (default: default)
                               Supported: default everything netinst purple
  -x, --version VERSION        What to name the image release as (default: rolling)
  -h, --help                   Show this help and exit

Installer options:
  -H, --hostname HOSTNAME      Set system host name (default: kali)
  -P, --packages PKGS          Install extra packages (comma/space separated list)

Apt caching proxy:
  Auto-detected: localhost:3142 (apt-cacher-ng), localhost:8000 (squid-deb-proxy).
  If detected and http_proxy is not set, http_proxy is exported automatically.

Supported environment variables:
  http_proxy  HTTP proxy URL, see README.md for details
  DEBUG       Print extra debug output
  Any --flag value can be pre-set via its env var (e.g. ARCH, BUILD_MIRROR, OUT_DIR)

Examples:
  build.sh
  build.sh --branch kali-rolling
  build.sh --install-deps --variant netinst
  build.sh -b kali-dev -v netinst -a arm64
```

_NOTA: Tres opciones no comparten el nombre de su variable: `--mirror` es `BUILD_MIRROR`, `--hostname` es `KALI_HOSTNAME` (bash ya define `HOSTNAME`) y `--output` es `OUT_DIR`. El resto de opciones usan su propio nombre en mayúsculas (por ejemplo, `--branch` es `BRANCH`)._

<!-- _NOTA: Definir el valor de una "--flag" como variable de entorno solo funciona realmente en el anfitrión (por ejemplo, `./build.sh`). `build-in-container.sh` pasa `OUT_DIR`, además de sus propias `HOST_UID`/`HOST_GID`; cualquier otra variable que definas se descarta._ -->

Para más información y/o ejemplos, consulta:

- [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md) (Español) / [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) (Inglés)
- [kali.org/docs/development/live-build-a-custom-kali-iso/](https://www.kali.org/docs/development/live-build-a-custom-kali-iso/)
- [kali-preseed-examples](https://gitlab.com/kalilinux/recipes/kali-preseed-examples)
- [live-build-config-examples](https://gitlab.com/kalilinux/recipes/live-build-config-examples)
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live)

## Compilación + valores personalizados

Usa `build.sh` o `build-in-container.sh`, según prefieras.
A partir de aquí usaremos `build.sh` por brevedad.

Las opciones por defecto generan una imagen de [Kali rolling](https://www.kali.org/docs/general-use/kali-branches/) para la arquitectura AMD64:

```console
$ sudo ./build.sh
┏━━(Kali Installer image)
┃  * Building a Kali Linux Installer image for amd64 architecture
┃ # System:
┃  * Build environment is host (bare metal)
┃  * Host architecture is amd64
┃  * Host distro is ubuntu
┃ # Build:
┃  * Branch              : kali-rolling
┃  * Build mirror        : http://http.kali.org/kali/
┃  * Keep temporary files: false
┃  * Output              : /home/kali/kali-installer/output/kali-linux-rolling-installer-amd64.iso
┃  * Variant             : default
┃  * Version             : rolling
┃ # Installer:
┃  * Additional packages :
┃  * Hostname            : kali
┃ # Proxy configuration:
┃  * No apt caching proxy detected
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[...]
```

- - -

Compila otra variante de imagen del instalador (`-v`/`--variant`), una con todas las herramientas o una instalación por red:

```console
$ sudo ./build.sh --variant everything
$
$ sudo ./build.sh --variant netinst
```

- - -

Si quieres depurar una ejecución fallida, puede ser útil conservar los artefactos intermedios (`-k`/`--keep`), así como usar un [mirror de Kali](https://www.kali.org/docs/community/kali-linux-mirrors/) concreto mediante `-m`/`--mirror`, con la mayor cantidad de salida posible (`DEBUG=1`):

```console
$ sudo DEBUG=1 ./build.sh --keep --mirror http://kali.download/kali
```

## Configuración de proxy de caché

Al compilar imágenes de sistemas operativos resulta útil disponer de un mecanismo de caché para no descargar todos los paquetes de Internet una y otra vez.
Con este fin, el script de compilación intenta detectar proxies de caché conocidos que estén ejecutándose en el anfitrión local. Primero consulta la configuración local de APT `Acquire::http::Proxy`. Si no está definida, intenta detectar `apt-cacher-ng` y `squid-deb-proxy` comprobando si hay un servicio escuchando en su puerto por defecto. Este mecanismo no funciona con `approx` (un proxy de caché de APT muy conocido), ya que se inicia automáticamente bajo demanda.

_NOTA: Esta detección solo se ejecuta con el mirror por defecto. Si pasas tu propio valor a `-m/--mirror`, se omite la detección._

Para anular esta detección, puedes exportar tú mismo la variable de entorno `http_proxy`.
Por ejemplo, si quieres usar un proxy que se ejecuta en tu máquina en el puerto `9876`, usa: `export http_proxy=http://127.0.0.1:9876`.
Si quieres asegurarte de no usar ningún proxy, usa: `$ http_proxy= ./build.sh`.

Como alternativa, puedes configurar un [mirror local de Kali](https://www.kali.org/docs/community/setting-up-a-kali-linux-mirror/).

## Desplegar la imagen del instalador

La `.iso` resultante es una imagen híbrida: se puede escribir en una unidad USB/tarjeta SD o grabar en un CD/DVD/Blu-ray para arrancar el instalador de Kali.
Si prefieres probarla sin alterar ningún sistema operativo existente, véase [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live).

### Grabar en una unidad USB (dd)

```console
$ lsblk
$ sudo dd if=output/kali-linux-rolling-installer-amd64.iso of=/dev/<usb-drive> bs=4M status=progress oflag=sync
```

_NOTA: Asegúrate de usar tu dispositivo USB real, como `sdb` en lugar de `<usb-drive>`._

**PRECAUCIÓN: ¡Esto formatea la unidad USB y borra todo su contenido!**

#### Desde Windows (balenaEtcher / Rufus)

Puedes usar [balenaEtcher](https://etcher.balena.io/) o [Rufus](https://rufus.ie/) para grabar la imagen en la unidad USB. Abre la herramienta, selecciona el archivo de imagen, selecciona el destino (la unidad USB) y graba.

### Ejecutar en QEMU

Al ser una ISO híbrida, también se puede ejecutar directamente con QEMU:

```console
$ sudo apt-get install --no-install-recommends \
    qemu-system-x86
$ qemu-system-x86_64 \
    -cdrom output/kali-linux-rolling-installer-amd64.iso \
    -enable-kvm \
    -cpu host \
    -m 4096 \
    -smp cores=4
```

## Soporte de arquitecturas

El script de compilación sigue aceptando `i386` (esto es lo que conserva este fork):

```console
$ sudo ./build.sh --arch i386 --variant netinst
```

_NOTA: `kali-rolling` ya no publica imágenes `installer-i386` en el mirror de Kali
(solo `amd64`, `arm64` y `armhf`). Por lo tanto, compilar una imagen i386 requiere un
mirror que todavía contenga las piezas del debian-installer de i386 (por ejemplo,
`kali-last-snapshot`, una instantánea antigua o un mirror local/parcial). Sin ellas,
la compilación se detiene con un error claro al descargar el instalador._

## Estructura

<!--
Sí, es un envoltorio de un envoltorio...

./build.sh -> simple-cdd -> debian-cd
-->

- `./build.sh` - el punto de entrada principal _(invoca `simple-cdd`, que a su vez dirige `debian-cd`)_
- `./build-in-container.sh` - envuelve `./build.sh` dentro del entorno del contenedor de compilación _(usando [`./Dockerfile`](./Dockerfile))_
- `./Dockerfile` - el contenedor de compilación
- `./kali-config/` - el árbol de configuración de `debian-cd`: `common/` (compartido) más un directorio `installer-*/` por variante _(`default`/`everything`/`netinst`/`purple`)_
- `./simple-cdd/` - la configuración del perfil de `simple-cdd` _(`profiles/`, `local_packages`, `disc-end-hook`, `simple-cdd.conf`)_
- `./docs/` - guías técnicas (inglés/español)
- `./packaging/` - artefactos de release reproducibles (`build-release.sh`: zip + deb)
- `./README.md` / `./README.es.md` - documentación en inglés / español

## Releases

Cada release etiquetada se publica con dos artefactos:

- `kali-installer-i386ver_<version>.zip` - archivo fuente del commit etiquetado
- `kali-installer-i386ver_<version>_all.deb` - paquete Debian que instala los scripts
  en `/usr/share/kali-installer-i386ver/` (con un envoltorio `kali-installer-i386ver`
  en `/usr/bin`)

Puedes reconstruir ambos localmente:

```console
$ ./packaging/build-release.sh 2026.10-i386
$ ls -1 dist/
```

## Resumen de CI

El pipeline de [`./.gitlab-ci.yml`](./.gitlab-ci.yml):

- **`lint`** - `shellcheck`/`yamllint`/`hadolint` sobre los scripts y el Dockerfile
- **`build_push_container`** - compila el contenedor de compilación ([`./Dockerfile`](./Dockerfile)) y lo [publica](https://gitlab.com/kalilinux/build-scripts/kali-installer/container_registry)

## Limitaciones conocidas

Hay algunas limitaciones conocidas al usar este script de compilación:

- [Docker rootless](https://docs.docker.com/engine/security/rootless/) no está probado
- `podman` rootless no está soportado por ahora, véase [Compilar desde dentro de un contenedor](#compilar-desde-dentro-de-un-contenedor)
- Compilar `i386` requiere un mirror que todavía incluya `installer-i386` (véase [Soporte de arquitecturas](#soporte-de-arquitecturas))
- En Debian/Ubuntu, `--install-deps` necesita root/sudo y acceso de red al mirror de Kali
- Cuando el `xorriso` del anfitrión no tiene `libjte` (p. ej. Ubuntu), la ISO omite las
  sumas opcionales de `-checksum_algorithm_iso` (se gestiona automáticamente, véase
  [sistemas anfitriones soportados](#sistemas-anfitriones-soportados))

_Si encuentras algo, [avísanos](https://gitlab.com/essential_repos/kali-installer-i-386-ver/-/issues)!_
