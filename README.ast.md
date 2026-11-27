# Script de compilación de Kali-Installer

_Constructor d'imáxenes ISO del instalador de Kali Linux, por mediación de `simple-cdd` (con `debian-cd`)._

Estos son los mesmos [build-scripts](https://gitlab.com/kalilinux/build-scripts) que l'[equipu de Kali](https://www.kali.org/) usa pa xenerar les imáxenes oficiales de Kali Linux, que s'atopen en [kali.org/get-kali/](https://www.kali.org/get-kali/).

Estes imáxenes puen usarse pa instalar Kali con distintes personalizaciones mientres la configuración, dende CD/DVD/Blu-ray/USB/sdCard. Pa poder arrancar en mou live (p. ex. probar Kali ensin alterar nengún sistema operativu esistente), mira [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live):
- [kali-installer](https://gitlab.com/kalilinux/build-scripts/kali-installer) usa [Simple-CDD](https://wiki.debian.org/Simple-CDD) _(que ye un envoltoriu de [debian-cd](https://wiki.debian.org/debian-cd))_
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live) usa [live-build](https://live-team.pages.debian.net/live-manual/html/live-manual/index.en.html)

_¡Construyi [el to Kali](https://www.kali.org/docs/introduction/kali-linux-image-overview/), güei!_

> **Notes sobre'l fork**
>
> Esti repositoriu ye un fork que caltién el **soporte pa i386 (32 bits)** que l'upstream de Kali
> descartó (`2e3b683 - Drop last remnants i386 support`). El restu sigue alineao col upstream.
>
> Esti fork tamién añade soporte de primer nivel pa anfitriones **Ubuntu** y **Debian**, asina que'l
> instalador pue construyise ensin tar sobre Kali mesmu. Mira
> [Compilar dende l'anfitrión (Debian / Ubuntu)](#compilar-dende-lanfitrión-debian--ubuntu).
>
> - Asturianu: [`README.ast.md`](./README.ast.md)
> - Guía téunica: [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) / [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md)

## Requisitos previos

_Recomendamos compilar nun anfitrión basáu en Linux, que coincida cola arquitectura deseyada._

Hai varies formes de preparar l'ambiente pa usar el build-script de kali-installer. Pues escoyer ente:

- `build.sh` - [Compilar directamente na to máquina](#compilar-dende-lanfitrión-kali)
- `build-in-container.sh` - [Compilar dende dientro d'un contenedor](#compilar-dende-dientro-dun-contenedor) _(como Docker o Podman)_ <!-- Debería funcionar con otras alternativas, pero no están probadas -->

Pa que `build.sh` funcione, **riquiere accesu de superusuariu** (p. ex. sudo o un contenedor con root). Sicasí, KVM nun fai falta.

### Sistemes operativos anfitriones soportaos

| Anfitrión | Estáu | Notes |
| ------------------------------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Kali Linux | Soportao (nativu) | Kali empaqueta too lo necesario. |
| Debian 11/12/13 (`bookworm`/`trixie`/...) | Soportao | Precisa'l `debian-cd`, `simple-cdd` y `kali-archive-keyring` de Kali (usa `--install-deps`). |
| Ubuntu 22.04 / 24.04 / 26.04+ | Soportao (probáu 26.04) | Precisa'l `debian-cd`, `simple-cdd` y `kali-archive-keyring` de Kali (usa `--install-deps`). |
| Otres derivaes de Debian | Meyor esfuerciu | Cualquier sistema con `ID_LIKE=debian` en `/etc/os-release`; usa `--install-deps`. |

`--install-deps` tamién resuelve'l problema de les instalaciones de Python de terceros
(Homebrew, pyenv, conda, ...) que tapan el `python3` de la distribución y rompen
`build-simple-cdd` con `ModuleNotFoundError: No module named 'simple_cdd'`.

El script tamién se las apaña con un `xorriso` compiláu **sin** estraición de plantilles
Jigdo (`libjte`), como'l d'Ubuntu. Nesi casu retira de forma tresparente la opción
`-checksum_algorithm_iso` de `debian-cd`, pa que la ISO se construya con normalidá (namái
s'omiten les sumes de comprobación extra opcionales). Mira la [guía téunica](./docs/TECHNICAL-GUIDE.md#36-xorriso-compatibility-jigdo-template-extraction).

### Espeyos y el componente `debian-installer`

El script baxa **tanto'l** pool de paquetes **como** les imáxenes `debian-installer`
(d-i) de `BUILD_MIRROR` (por defectu `http://http.kali.org/kali`). Toos los espeyos
estándar de Kali inclúin `debian-installer` pa `amd64`, `arm64` y `armhf`, asina que'l
valor por defectu funciona directamente pa eses arquitectures.

`i386` ye distintu: Kali dexó les imáxenes del instalador i386 na versión 2024.4, polo que
**nengún espeyu públicu de Kali ufierta anguaño `installer-i386`** (comprováu en
`http.kali.org`, `old.kali.org` y `archive.kali.org`, pa les versiones 2023.4 … 2024.3 y
pa `kali-rolling`/`kali-dev`/`kali-last-snapshot`). El script detéctalo dende'l principiu
y falla con un mensaxe claru en llugar de baxar ~1 GB primero. Pa construyir un netinst
i386 debes apuntar `--mirror` / `BUILD_MIRROR` a un espeyu o archivu local que siga
conteniendo `dists/<branch>/main/installer-i386/current/images/`.

- - -

Primero instala git y asegúrate de clonar el repositoriu localmente:

```console
$ sudo apt-get install --no-install-recommends \
    git ca-certificates
$ git clone https://gitlab.com/essential_repos/kali-installer-i-386-ver.git
$ cd ./kali-installer-i-386-ver/
```

### Compilar dende l'anfitrión (Kali)

Pa compilar directamente na to máquina con `build.sh`, instala les dependencies de compilación:

```console
$ sudo apt-get install --no-install-recommends \
    simple-cdd debian-cd \
    cpio \
    mtools \
    dosfstools \
    xorriso
```

- - -

Ahora yá puedes usar `./build.sh`, que va xenerar una ISO del instalador de Kali directamente na to máquina.

### Compilar dende l'anfitrión (Debian / Ubuntu)

La forma más sencilla ye dexar que'l script instale too lo que precisa. Va usar `apt`
pa los paquetes de la distribución y va baxar `debian-cd`, `simple-cdd` y
`kali-archive-keyring` (los parcheaos por Kali) direutamente del espeyu de Kali:

```console
$ sudo ./build.sh --install-deps --variant netinst
```

Si prefieres facelo a mano, instala primero les dependencies base y darréu los paquetes de Kali:

```console
$ sudo apt-get install --no-install-recommends \
    ca-certificates wget gzip \
    cpio mtools dosfstools xorriso reprepro
$ sudo apt-get install --no-install-recommends \
    ./kali-archive-keyring_*.deb \
    ./simple-cdd_*.deb \
    ./debian-cd_*.deb
```

Baxa estos trés ficheros `.deb` del [pool de Kali](https://http.kali.org/kali/pool/)
(o dexa que `--install-deps` lo faiga, que tamién verifica les sos sumes SHA256).

_NOTA: El `debian-cd` propiu de Debian/Ubuntu **non** contién la configuración
`data/kali-rolling` de Kali, y el so `simple-cdd` pue ser anterior a `0.6.10`. El script
detecta dambos casos al arrancar y muestra un mensaxe d'error claru._

- - -

Ahora yá puedes siguir [Compilar dende l'anfitrión (Kali)](#compilar-dende-lanfitrión-kali) pa instalar les dependencies de compilación.

### Compilar dende dientro d'un contenedor

_Saltamos la configuración del software de contenedores._

Si prefieres compilar dende dientro d'un contenedor, precisas instalar y configurar `docker` o `podman` na to máquina.

- `docker` rique que l'usuariu se añada al grupu de Docker, o usar la cuenta root (p. ex. `$ sudo ./build-in-container.sh`).
- `podman` probóse con root (p. ex. `$ sudo ./build-in-container.sh`); sicasí, el mou rootless nun ta soportao agora mesmo.

- - -

`build-in-container.sh` ye un envoltoriu sobre `build.sh`. Detecta qué motor de contenedores compatible con OCI usar, encárgase de crear la [imaxe del contenedor](./Dockerfile) si nun esiste, y arranca'l contenedor pa facer la compilación dende dientro.

Tienes tres formes d'apurrir la imaxe del contenedor:

```console
$ # Option #1 - Automated build (recommended)
$ ./build-in-container.sh
$ ./build-in-container.sh --force   # If you need to rebuild the image from scratch
$
$
$
$ # Option #2 - Manual build
$ docker build -t kali-build/kali-installer .
$ # ...OR...
$ podman build -t kali-build/kali-installer .
$
$
$
$ # Option #3 - Use the pre-generated
$ docker pull registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest
$ docker tag registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest kali-build/kali-installer
$ # ...OR...
$ podman pull registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest
$ podman tag registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest kali-build/kali-installer
$
$ # ...then point the build at it:
$ ./build-in-container.sh                                                                           # Locally built (automated or manual)
$ IMAGE=registry.gitlab.com/kalilinux/build-scripts/kali-installer:latest ./build-in-container.sh   # Pre-generated
```

- - -

Si tienes `docker` y `podman` instalaos, `build-in-container.sh` va usar `podman` por defectu. Pa camudalo, antepón `CONTAINER=docker` a `./build-in-container.sh`:

```console
$ CONTAINER=docker ./build-in-container.sh [...]
```

- - -

Ahora yá puedes usar `./build-in-container.sh` (en llugar de `./build.sh`) pa compilar una imaxe.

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

_NOTA: Trés opciones nun comparten el nome de la so variable: `--mirror` ye `BUILD_MIRROR`, `--hostname` ye `KALI_HOSTNAME` (bash yá define `HOSTNAME`) y `--output` ye `OUT_DIR`. Les demás opciones usen el so propiu nome en mayúscules (p. ex. `--branch` ye `BRANCH`)._

<!-- _NOTE: Setting a "--flag" value as an environment variable only really works on the host (e.g. `./build.sh`). `build-in-container.sh` passes `OUT_DIR` through, plus its own `HOST_UID`/`HOST_GID`; every other variable you set is dropped._ -->

Pa más información y/o exemplos, mira:

- [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) (Inglés) / [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md) (Español)
- [kali.org/docs/development/live-build-a-custom-kali-iso/](https://www.kali.org/docs/development/live-build-a-custom-kali-iso/)
- [kali-preseed-examples](https://gitlab.com/kalilinux/recipes/kali-preseed-examples)
- [live-build-config-examples](https://gitlab.com/kalilinux/recipes/live-build-config-examples)
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live)

## Compilación + valores personalizaos

Usa `build.sh` o `build-in-container.sh`, según prefieras.
D'equí pa adelante usaremos `build.sh` por brevedá.

Les opciones por defectu xeneren una imaxe de [Kali rolling](https://www.kali.org/docs/general-use/kali-branches/), pa la arquitectura AMD64:

```console
$ sudo ./build.sh
┏━━(Kali Installer image)
┃  * Building a Kali Linux Installer image for amd64 architecture
┃ # System:
┃  * Build environment is host (bare metal)
┃  * Host architecture is amd64
┃  * Host distro is kali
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

Compila otra variante d'imaxe del instalador (`-v`/`--variant`), una con toles ferramientes o una instalación per rede:

```console
$ sudo ./build.sh --variant everything
$
$ sudo ./build.sh --variant netinst
```

- - -

Si quies depurar una execución fallida, pue ser útil caltener los artefactos intermedios (`-k`/`--keep`), amás d'usar un [espeyu de Kali](https://www.kali.org/docs/community/kali-linux-mirrors/) concretu por mediu de `-m`/`--mirror`, cola mayor cantidá de salida posible (`DEBUG=1`):

```console
$ sudo DEBUG=1 ./build.sh --keep --mirror http://kali.download/kali
```

## Configuración del proxy de caché

Al construyir imáxenes de sistemes operativos, ye útil tener un mecanismu de caché pa evitar baxar toos los paquetes d'Internet una y otra vez.
Pa eso, el script intenta detectar proxies de caché conocíos que puedan tar funcionando nel anfitrión local. Primero mira la configuración local d'APT `Acquire::http::Proxy`. Si nun ta definida, entós intenta detectar `apt-cacher-ng` y `squid-deb-proxy` comprobando si hai un serviciu escuchando nel so puertu por defectu. Esti mecanismu nun funciona con `approx` (un proxy de caché d'APT bien conocíu), porque s'arranca baxo demanda.

_NOTA: Esta detección namái s'executa col espeyu por defectu. Si pasas el to propiu valor a `-m/--mirror`, la detección omítese._

Pa anular esta detección, puedes exportar tu mesmu la variable d'ambiente `http_proxy`.
Por exemplu, si quieres usar un proxy que funciona na to máquina nel puertu `9876`, usa: `export http_proxy=http://127.0.0.1:9876`.
Si quieres asegurarte de nun usar nengún proxy, usa: `$ http_proxy= ./build.sh`.

Como alternativa, puedes configurar un [espeyu local de Kali](https://www.kali.org/docs/community/setting-up-a-kali-linux-mirror/).

## Desplegar la imaxe del instalador

La `.iso` resultante ye una imaxe híbrida: pue escribise nuna unidá USB/sdCard o grabase nun CD/DVD/Blu-ray pa arrancar l'instalador de Kali.
Si prefieres probala ensin alterar nengún sistema operativu esistente, mira [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live).

### Grabar nuna unidá USB (dd)

```console
$ lsblk
$ sudo dd if=output/kali-linux-rolling-installer-amd64.iso of=/dev/<usb-drive> bs=4M status=progress oflag=sync
```

_NOTA: Asegúrate d'usar el to dispositivu USB real, como `sdb` en llugar de `<usb-drive>`._

**CUIDÁU: ¡Esto formatea la unidá USB y borra tolo que tien!**

#### Dende Windows (balenaEtcher / Rufus)

Pues usar [balenaEtcher](https://etcher.balena.io/) o [Rufus](https://rufus.ie/) pa grabar la imaxe na unidá USB. Abre la ferramienta, selecciona'l ficheru d'imaxe, selecciona'l destín (la unidá USB) y graba.

### Executar en QEMU

Al ser una ISO híbrida, tamién pue executase direutamente con QEMU:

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

## Soporte d'arquitectures

El script de compilación sigue aceutando `i386` (esto ye lo que caltién esti fork):

```console
$ sudo ./build.sh --arch i386 --variant netinst
```

_NOTA: `kali-rolling` yá nun publica imáxenes `installer-i386` nel espeyu de Kali
(namái `amd64`, `arm64` y `armhf`). Por tanto, compilar una imaxe i386 rique un
espeyu que siga teniendo les pieces del debian-installer d'i386 (p. ex.
`kali-last-snapshot`, una instantánea antigua o un espeyu local/parcial). Ensines,
la compilación detiénse con un error claru al baxar l'instalador._

## Estructura

<!--
Sí, esto ye un envoltoriu d'un envoltoriu...

./build.sh -> simple-cdd -> debian-cd
-->

- `./build.sh` - el puntu d'entrada principal _(llama a `simple-cdd`, que dirixe `debian-cd`)_
- `./build-in-container.sh` - envuelve `./build.sh` dientro del ambiente de contenedor auxiliar _(usando [`./Dockerfile`](./Dockerfile))_
- `./Dockerfile` - el contenedor auxiliar de compilación
- `./kali-config/` - l'árbol de configuración de `debian-cd`: `common/` (compartío) más un directoriu `installer-*/` por variante _(`default`/`everything`/`netinst`/`purple`)_
- `./simple-cdd/` - la configuración del perfil de `simple-cdd` _(`profiles/`, `local_packages`, `disc-end-hook`, `simple-cdd.conf`)_
- `./docs/` - guíes téuniques (inglés/español)
- `./packaging/` - artefactos de llanzamientu reproducibles (`build-release.sh`: zip + deb)
- `./README.md` / `./README.es.md` / `./README.ast.md` - documentación n'inglés, español y asturianu

## Llanzamientos

Cada versión etiquetada publícase con dos ficheros:

- `kali-installer-i386ver_<version>.zip` - archivu de códigu fonte del commit etiquetáu
- `kali-installer-i386ver_<version>_all.deb` - paquete Debian que instala los scripts
  en `/usr/share/kali-installer-i386ver/` (con un envoltorio `kali-installer-i386ver`
  en `/usr/bin`)

Pues reconstruyir dambos localmente:

```console
$ ./packaging/build-release.sh 2026.10-i386
$ ls -1 dist/
```

## Resumen de CI

El pipeline [`./.gitlab-ci.yml`](./.gitlab-ci.yml):

- **`lint`** - `shellcheck`/`yamllint`/`hadolint` sobre los scripts y el Dockerfile
- **`build_push_container`** - construyi'l contenedor auxiliar de compilación ([`./Dockerfile`](./Dockerfile)) y [publícalu](https://gitlab.com/kalilinux/build-scripts/kali-installer/container_registry)

## Limitaciones conocíes

Hai delles limitaciones conocíes al usar esti build-script:

- [Docker rootless](https://docs.docker.com/engine/security/rootless/) nun ta probao
- `podman` rootless nun ta soportao agora mesmo, mira [Compilar dende dientro d'un contenedor](#compilar-dende-dientro-dun-contenedor)
- Compilar `i386` rique un espeyu que siga ufiertando `installer-i386` (mira [Soporte d'arquitectures](#soporte-darquitectures))
- En Debian/Ubuntu, `--install-deps` precisa root/sudo y accesu de rede al espeyu de Kali
- Cuando'l `xorriso` del anfitrión nun tien `libjte` (p. ex. Ubuntu), la ISO omite les
  sumes opcionales de `-checksum_algorithm_iso` (xestionase automáticamente, mira [sistemes operativos anfitriones soportaos](#sistemes-operativos-anfitriones-soportaos))

_Si atopes daqué, [avísanos](https://gitlab.com/essential_repos/kali-installer-i-386-ver/-/issues)!_
