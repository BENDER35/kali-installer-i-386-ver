# Kali-Installer Build-Script

_Kali Linux installer ISO builder, via `simple-cdd` (with `debian-cd`)._

These are the same [build-scripts](https://gitlab.com/kalilinux/build-scripts) that the [Kali team](https://www.kali.org/) uses to generate the official Kali Linux base images, found on [kali.org/get-kali/](https://www.kali.org/get-kali/).

These images can be used to install Kali with various customization during setup, from a CD/DVD/Blu-ray/USB/sdCard. For being able to live boot (e.g. try Kali out without altering any existing operating system), see [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live):
- [kali-installer](https://gitlab.com/kalilinux/build-scripts/kali-installer) uses [Simple-CDD](https://wiki.debian.org/Simple-CDD) _(which is a wrapper for [debian-cd](https://wiki.debian.org/debian-cd))_
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live) uses [live-build](https://live-team.pages.debian.net/live-manual/html/live-manual/index.en.html)

_Build [your Kali](https://www.kali.org/docs/introduction/kali-linux-image-overview/), today!_

> **Fork notes**
>
> This repository is a fork that keeps the **i386 (32-bit) support** which upstream Kali
> dropped (`2e3b683 - Drop last remnants i386 support`). Everything else tracks upstream.
>
> This fork also adds first-class support for **Ubuntu** and **Debian** hosts, so the
> installer can be built without being on Kali itself. See
> [Build From The Host (Debian / Ubuntu)](#build-from-the-host-debian--ubuntu).
>
> - Español: [`README.es.md`](./README.es.md)
> - Technical guide: [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) / [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md)

## Prerequisites

_We recommend building on a Linux-based host, which matches the desired architecture._

There are various ways to get ready to use kali-installer build-script. You can either:

- `build.sh` - [Build straight from your machine](#build-from-the-host-kali)
- `build-in-container.sh` - [Build from within a container](#build-from-within-a-container) _(such as Docker or Podman)_ <!-- Should be able to use other alts, but they are untested -->

For `build.sh` to work, it **will require super user access** (e.g. sudo or a rootful container). However, KVM isn't required.

### Supported host operating systems

| Host                                        | Status                     | Notes                                                                                                         |
| ------------------------------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Kali Linux                                  | Supported (native)         | Everything is packaged by Kali.                                                                               |
| Debian 11/12/13 (`bookworm`/`trixie`/...)    | Supported                  | Needs Kali's `debian-cd`, `simple-cdd` and `kali-archive-keyring` (use `--install-deps`).                     |
| Ubuntu 22.04 / 24.04 / 26.04+               | Supported (tested 26.04)   | Needs Kali's `debian-cd`, `simple-cdd` and `kali-archive-keyring` (use `--install-deps`).                     |
| Other Debian derivatives                    | Best effort                | Anything with `ID_LIKE=debian` in `/etc/os-release`; use `--install-deps`.                                    |

`--install-deps` also works around third-party Python installations (Homebrew, pyenv,
conda, ...) which otherwise shadow the distro's `python3` and break `build-simple-cdd`
with `ModuleNotFoundError: No module named 'simple_cdd'`.

The script also copes with a `xorriso` that was built **without** Jigdo Template
Extraction (`libjte`), such as Ubuntu's. In that case it transparently drops the
`-checksum_algorithm_iso` option from `debian-cd`, so the ISO builds normally (it just
omits the optional extra checksums). See the [technical guide](./docs/TECHNICAL-GUIDE.md#36-xorriso-compatibility-jigdo-template-extraction).

### Mirrors and the `debian-installer` component

The script fetches **both** the package pool and the `debian-installer` (d-i) images from
`BUILD_MIRROR` (default `http://http.kali.org/kali`). Every standard Kali mirror ships
`debian-installer` for `amd64`, `arm64` and `armhf`, so the default works out of the box
for those architectures.

`i386` is different: Kali dropped i386 installer images in 2024.4, so **no public Kali
mirror currently provides `installer-i386`** (verified against `http.kali.org`,
`old.kali.org` and `archive.kali.org`, for releases 2023.4 … 2024.3 and for
`kali-rolling`/`kali-dev`/`kali-last-snapshot`). The script detects this up front and
fails fast with a clear message instead of downloading ~1 GB first. To build an i386
netinst you must point `--mirror` / `BUILD_MIRROR` at a mirror or local archive that
still contains `dists/<branch>/main/installer-i386/current/images/`.

- - -

First install git, and make sure that the repository is cloned locally:

```console
$ sudo apt-get install --no-install-recommends \
    git ca-certificates
$ git clone https://gitlab.com/essential_repos/kali-installer-i-386-ver.git
$ cd ./kali-installer-i-386-ver/
```

### Build From The Host (Kali)

To build directly on your host, with `build.sh`, install the build dependencies:

```console
$ sudo apt-get install --no-install-recommends \
    simple-cdd debian-cd \
    cpio \
    mtools \
    dosfstools \
    xorriso
```

- - -

Now you can use `./build.sh`, which will build a Kali installer ISO straight on your machine.

### Build From The Host (Debian / Ubuntu)

The easiest way is to let the script install everything it needs. It will use `apt` for
the distro packages and pull Kali's patched `debian-cd`, `simple-cdd` and
`kali-archive-keyring` straight from the Kali mirror:

```console
$ sudo ./build.sh --install-deps --variant netinst
```

If you prefer to do it by hand, install the base dependencies and then Kali's packages:

```console
$ sudo apt-get install --no-install-recommends \
    ca-certificates wget gzip \
    cpio mtools dosfstools xorriso reprepro
$ sudo apt-get install --no-install-recommends \
    ./kali-archive-keyring_*.deb \
    ./simple-cdd_*.deb \
    ./debian-cd_*.deb
```

Download those three `.deb` files from the [Kali pool](https://http.kali.org/kali/pool/)
(or let `--install-deps` do it, which also verifies their SHA256 sums).

_NOTE: Debian/Ubuntu's own `debian-cd` does **not** contain Kali's `data/kali-rolling`
configuration, and their `simple-cdd` may be older than `0.6.10`. Both are detected at
startup with a clear error message._

- - -

Now you can follow [Build From The Host (Kali)](#build-from-the-host-kali) to install build dependencies.

### Build From Within A Container

_We will skip over setting up any container software._

If you prefer to build from within a container, you will need to install and configure either `docker` or `podman` on your machine.

- `docker` requires the user to be added to the Docker group, or using the root account (e.g. `$ sudo ./build-in-container.sh`).
- `podman` has been tested with rootful (e.g. `$ sudo ./build-in-container.sh`), however rootless is not supported at this time.

- - -

`build-in-container.sh` is a wrapper on top of `build.sh`. It detects which OCI-compliant container engine to use, takes care of creating the [container image](./Dockerfile) if missing, and then it starts the container to perform the build from within.

You have three ways to provide the container image:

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

If you have both `docker` and `podman` installed, `build-in-container.sh` will default to using `podman`. To change this, prefix `CONTAINER=docker` before `./build-in-container.sh`:

```console
$ CONTAINER=docker ./build-in-container.sh [...]
```

- - -

Now you can use `./build-in-container.sh` (rather than `./build.sh`), to build an image.

## Help

```console
$ ./build.sh --help
Usage: build.sh [OPTIONS]

Build a Kali Linux Installer image.

Build options:
  -a, --arch ARCH              Build an image for this architecture (default: amd64)
                               Supported: amd64 arm64 armhf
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

_NOTE: Three flags do not share their variable's name: `--mirror` is `BUILD_MIRROR`, `--hostname` is `KALI_HOSTNAME` (bash already sets `HOSTNAME`) and `--output` is `OUT_DIR`. Every other flag is its own name, upper-cased (e.g. `--branch` is `BRANCH`)._

<!-- _NOTE: Setting a "--flag" value as an environment variable only really works on the host (e.g. `./build.sh`). `build-in-container.sh` passes `OUT_DIR` through, plus its own `HOST_UID`/`HOST_GID`; every other variable you set is dropped._ -->

For more information and/or examples, please see:

- [`docs/TECHNICAL-GUIDE.md`](./docs/TECHNICAL-GUIDE.md) (English) / [`docs/GUIA-TECNICA.md`](./docs/GUIA-TECNICA.md) (Español)
- [kali.org/docs/development/live-build-a-custom-kali-iso/](https://www.kali.org/docs/development/live-build-a-custom-kali-iso/)
- [kali-preseed-examples](https://gitlab.com/kalilinux/recipes/kali-preseed-examples)
- [live-build-config-examples](https://gitlab.com/kalilinux/recipes/live-build-config-examples)
- [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live)

## Build + Custom Values

Use either `build.sh` or `build-in-container.sh`, at your preference.
From this point we will use `build.sh` for brevity.

The default options will build a [Kali rolling](https://www.kali.org/docs/general-use/kali-branches/) image, for AMD64 architecture:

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

Build a different installer image variant (`-v`/`--variant`), one which has every tool, or a network install:

```console
$ sudo ./build.sh --variant everything
$
$ sudo ./build.sh --variant netinst
```

- - -

If you wish to debug a failed run, it might be handy to keep the intermediary build artifacts around afterwards (`-k`/`--keep`), as well as to pull from a specific [Kali mirror](https://www.kali.org/docs/community/kali-linux-mirrors/) using `-m`/`--mirror`, with as much output as possible (`DEBUG=1`):

```console
$ sudo DEBUG=1 ./build.sh --keep --mirror http://kali.download/kali
```

## Caching Proxy Configuration

When building OS images, it is useful to have a caching mechanism in place, to avoid downloading all the packages from the Internet, again and again.
To this effect, the build script attempts to detect known caching proxies that would be running on the local host. It first refers to the local APT configuration `Acquire::http::Proxy`. If not set, it then tries to detect `apt-cacher-ng` and `squid-deb-proxy` by checking if a service is listening on their default port. This mechanism doesn't work for `approx` (a well-known APT caching proxy), as it's auto-started on demand.

_NOTE: This detection only runs when using the default mirror. If you pass your own `-m/--mirror` value, detection is skipped._

To override this detection, you can export the environment variable `http_proxy` yourself.
For example, if you want to use a proxy that is running on your machine on the port `9876`, use: `export http_proxy=http://127.0.0.1:9876`.
If you want to make sure that no proxy is used, use: `$ http_proxy= ./build.sh`.

Alternatively, you can set up a [local Kali mirror](https://www.kali.org/docs/community/setting-up-a-kali-linux-mirror/).

## Deploy Installer Image

The resulting `.iso` is a hybrid image: it can be written to a USB/sdCard drive, or burned to a CD/DVD/Blu-ray, to boot the Kali installer.
If you would rather try it out, without altering any existing operating system(s), see [kali-live](https://gitlab.com/kalilinux/build-scripts/kali-live).

### Flash to a USB drive (dd)

```console
$ lsblk
$ sudo dd if=output/kali-linux-rolling-installer-amd64.iso of=/dev/<usb-drive> bs=4M status=progress oflag=sync
```

_NOTE: Make sure to use your actual USB device, such as `sdb` instead of `<usb-drive>`._

**CAUTION: This will format the USB drive and erase all its contents!**

#### From Windows (balenaEtcher / Rufus)

You can use [balenaEtcher](https://etcher.balena.io/) or [Rufus](https://rufus.ie/) to flash the image onto the USB drive. Start the tool, select the image file, select the target (the USB drive), then flash.

### Running in QEMU

Being a hybrid ISO, it can also be run directly with QEMU:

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

## Architecture support

The build script still accepts `i386` (this is what this fork preserves):

```console
$ sudo ./build.sh --arch i386 --variant netinst
```

_NOTE: `kali-rolling` no longer publishes `installer-i386` images on the Kali mirror
(only `amd64`, `arm64` and `armhf`). Building an i386 image therefore needs a mirror
which still carries the i386 debian-installer bits (e.g. `kali-last-snapshot`, an older
snapshot, or a local/partial mirror). Without those, the build stops with a clear
error while fetching the installer._

## Structure

<!--
Yes, this is a wrapper, for a wrapper...

./build.sh -> simple-cdd -> debian-cd
-->

- `./build.sh` - the main entrypoint _(calls `simple-cdd`, which drives `debian-cd`)_
- `./build-in-container.sh` - wraps `./build.sh` inside the build-helper container environment _(using [`./Dockerfile`](./Dockerfile))_
- `./Dockerfile` - the build-helper container
- `./kali-config/` - the `debian-cd` config tree: `common/` (shared) plus one `installer-*/` directory per variant _(`default`/`everything`/`netinst`/`purple`)_
- `./simple-cdd/` - the `simple-cdd` profile config _(`profiles/`, `local_packages`, `disc-end-hook`, `simple-cdd.conf`)_
- `./docs/` - technical guides (English/Spanish)
- `./packaging/` - reproducible release artifacts (`build-release.sh`: zip + deb)
- `./README.md` / `./README.es.md` - English / Spanish documentation

## Releases

Every tagged release is published with two assets:

- `kali-installer-i386ver_<version>.zip` - source archive of the tagged commit
- `kali-installer-i386ver_<version>_all.deb` - Debian package installing the scripts
  under `/usr/share/kali-installer-i386ver/` (with a `kali-installer-i386ver` wrapper in
  `/usr/bin`)

You can rebuild both locally:

```console
$ ./packaging/build-release.sh 2026.10-i386
$ ls -1 dist/
```

## CI Overview

The [`./.gitlab-ci.yml`](./.gitlab-ci.yml) pipeline:

- **`lint`** - `shellcheck`/`yamllint`/`hadolint` against the scripts and Dockerfile
- **`build_push_container`** - builds the build-helper container ([`./Dockerfile`](./Dockerfile)) and [publishes it](https://gitlab.com/kalilinux/build-scripts/kali-installer/container_registry)

## Known Limitations

There are a few known limitations of using this build-script:

- [Docker rootless](https://docs.docker.com/engine/security/rootless/) is untested
- `podman` rootless is not supported at this time, see [Build From Within A Container](#build-from-within-a-container)
- Building `i386` requires a mirror which still ships `installer-i386` (see [Architecture support](#architecture-support))
- On Debian/Ubuntu, `--install-deps` needs root/sudo and network access to the Kali mirror
- When the host's `xorriso` lacks `libjte` (e.g. Ubuntu), the ISO omits the optional
  `-checksum_algorithm_iso` checksums (handled automatically, see [host operating systems](#supported-host-operating-systems))

_If you find something, [let us know](https://gitlab.com/essential_repos/kali-installer-i-386-ver/-/issues)!_

## Uso en Windows

- **WSL2 (recomendado):** `wsl --install`, después abre Ubuntu y ejecuta los scripts `.sh` como en Linux.
- **PowerShell nativo:** los scripts de espejo tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "tu-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si el script principal solo existe en Bash, ejecútalo desde WSL o Git Bash.


## Uso en Android

- **Termux (recomendado):** instala Termux desde F-Droid y ejecuta `pkg update && pkg install git openssh`; después clona el repositorio con `git clone <url>`.
- **Scripts de espejo para Termux:** están en `scripts/` con el sufijo `.termux.sh`:

```bash
export GITLAB_TOKEN="tu-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="tu-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` originales también funcionan en Termux. Si alguna herramienta requiere escritorio, usa `proot-distro install ubuntu`.

<!-- PLATAFORMAS:INICIO -->
## Plataformas: Windows · Android (APK) · Termux y espejo GitHub <-> GitLab

| Plataforma | Versión en este repo | Uso |
|---|---|---|
| Linux | Programa principal del repo (`build-in-container.sh`) | Ejecuta el programa como indica el README principal |
| Windows | `windows/kali-installer-i-386-ver.cmd` / `windows/kali-installer-i-386-ver.ps1` | `powershell -ExecutionPolicy Bypass -File windows\kali-installer-i-386-ver.ps1 --list` · `windows\kali-installer-i-386-ver.cmd` |
| Android (APK) | `android/kali-installer-i-386-ver.apk` (WebView + puente a Termux) | Instala el APK y pulsa «Ejecutar en Termux» (requiere Termux de F-Droid) |
| Termux | `termux/kali-installer-i-386-ver.sh` | `bash termux/kali-installer-i-386-ver.sh --install` · `bash termux/kali-installer-i-386-ver.sh --list` · `bash termux/kali-installer-i-386-ver.sh --run 1` |

- **Espejo bidireccional automático:** GitHub: https://github.com/BENDER35/kali-installer-i-386-ver · GitLab: https://gitlab.com/BENDER_5000/kali-installer-i-386-ver
- GitLab → GitHub: *push mirror* nativo de GitLab (Settings → Repository → Mirroring) + respaldo `mirror-pull-gitlab.yml`.
- GitHub → GitLab: workflow `mirror-to-gitlab.yml` + `scripts/mirror.sh --to gitlab` (sin `--force`; si diverge, avisa).
- Verificar sin escribir: `bash scripts/mirror.sh --to gitlab --verify` y `bash scripts/mirror.sh --to github --verify`.
- Detalle completo y comandos de compilación: [`PLATAFORMAS.md`](PLATAFORMAS.md).
<!-- PLATAFORMAS:FIN -->

---

## Versión para Linux de bajos recursos / equipos antiguos (release aparte)

Se publica una release separada **`v2026.12.20-lowres`** pensada para equipos con pocos recursos o hardware antiguo.

### Artefactos (según el proyecto)
- `*-linux-portable.zip` / `.tar.gz`: paquete portable para Linux (scripts/JAR/binarios incluidos cuando aplica).
- `*_all.deb` / `*_amd64.deb`: paquete Debian/Ubuntu.
- `*-windows-x64.zip`: ejecutable/paquete para Windows x64 (cuando aplica).
- `*-linux-x64.zip`, `*-linux-arm64.zip`, `*-linux-armhf.zip`: binarios Linux (cuando aplica).
- `*.jar`: ejecutable Java (requiere JRE 8+), opción ligera para equipos antiguos.

### Recomendaciones para equipos antiguos / bajos recursos
- Preferir el binario/script/ JAR más simple (menor RAM/CPU).
- En Linux usar `.deb` o el paquete portable `.tar.gz`.
- Evitar modos con historial completo o ejecución paralela masiva; usar opciones de límite cuando existan.
- No requiere GPU ni servicios en segundo plano.
