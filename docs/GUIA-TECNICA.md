# Guía técnica — Kali Installer Build Script (fork con soporte i386)

Este documento explica cómo se generan las imágenes del instalador, cómo están
estructurados los scripts y cómo operar, depurar y publicar este fork en Kali, Debian
y Ubuntu.

- Español: este archivo
- English: [`TECHNICAL-GUIDE.md`](./TECHNICAL-GUIDE.md)
- Documentación de usuario: [`../README.es.md`](../README.es.md) / [`../README.md`](../README.md)

---

## 1. Alcance de este fork

El proyecto upstream de Kali eliminó las imágenes de instalador de 32 bits en el commit
`2e3b683` ("Drop last remnants i386 support"). Este fork parte del último commit que
todavía soporta i386 (`1d4f1f5`, "Tweak OUT_FILENAME") y conserva:

- `i386` en `SUPPORTED_ARCHITECTURES`
- el manejo del kernel/udebs `686-pae` en `simple-cdd/simple-cdd.conf`
- el ajuste de `exclude-udebs-i386` en `build.sh`

Además, este fork añade:

- soporte de anfitrión para **Debian** y **Ubuntu** (no solo Kali)
- `--install-deps` para preparar la cadena de herramientas en anfitriones no-Kali
- correcciones de compatibilidad con GnuPG moderno (`keyboxd`) y con instalaciones
  de Python de terceros
- documentación en inglés/español y empaquetado reproducible de releases

---

## 2. Visión general de la arquitectura

```
./build.sh
   │  analiza flags, valida el anfitrión, detecta proxies
   │
   ├─ copia /usr/share/debian-cd  ->  simple-cdd/debian-cd   (por compilación, desechable)
   ├─ parchea el árbol de datos de debian-cd (tema GRUB, udebs i386)
   ├─ materializa kali-config/installer-<variant>/packages
   │     -> simple-cdd/profiles/kali.downloads
   │     -> simple-cdd/profiles/kali.packages   (solo con -P/--packages)
   │
   └─ build-simple-cdd  (Python, del paquete `simple-cdd`)
         │  lee simple-cdd/simple-cdd.conf + simple-cdd/profiles/*
         │  replica los .deb/.udeb necesarios con `reprepro`/`wget`
         │
         └─ debian-cd  (Perl/shell, desde /usr/share/debian-cd)
               │  construye el árbol del disco en simple-cdd/tmp/
               │  ejecuta simple-cdd/disc-end-hook al final de cada disco
               └─ xorriso / mtools / dosfstools
                     └─ simple-cdd/images/kali-*.iso
                           └─ movida a ${OUT_DIR}/${OUT_FILENAME}
```

La ISO final es una **imagen híbrida**: arranca por BIOS y UEFI, y se puede escribir en
medios ópticos o en un USB con `dd`. Contiene un mini instalador de Debian
(debian-installer) más un repositorio APT local con los paquetes de la variante.

---

## 3. Requisitos del anfitrión y compatibilidad

### 3.1 Anfitriones soportados

`build.sh` llama a `detect_distro()`, que normaliza `/etc/os-release` a `kali`,
`debian`, `ubuntu` u `other` (las derivadas se resuelven mediante `ID_LIKE`).
Cualquier anfitrión con `ID_LIKE=debian` se acepta; sin `/etc/debian_version` se
rechaza con `Non Debian-based OS`.

Versiones mínimas de paquetes (comprobadas por `require_package()`):

| Paquete      | Mínimo         | Motivo                                                           |
| ------------ | -------------- | ---------------------------------------------------------------- |
| `debian-cd`  | `3.2.1+kali1`  | Fork parcheado por Kali, incluye `data/kali-rolling/`            |
| `simple-cdd` | `0.6.10`       | `--auto-profiles`, `--debian-mirror` y soporte moderno de Python 3 |

Además, `check_os()` exige que exista el directorio
`/usr/share/debian-cd/data/kali-rolling`. El `debian-cd` de Debian y Ubuntu **no** lo
incluye, por lo que el paquete de Kali es obligatorio en anfitriones no-Kali.

### 3.2 Instalación de dependencias: `--install-deps`

`install_deps()` realiza:

1. `apt-get update`
2. instalación de `ca-certificates wget gzip cpio mtools dosfstools xorriso reprepro`
3. en Kali: `apt-get install simple-cdd debian-cd kali-archive-keyring`
4. en Debian/Ubuntu: descarga los tres paquetes del mirror de Kali
   (`kali-archive-keyring`, `simple-cdd`, `debian-cd`), verifica su SHA256 con
   `dists/kali-rolling/main/binary-amd64/Packages.gz` y los instala con
   `apt-get install ./*.deb` para que apt resuelva las dependencias.

Debe ejecutarse como root (o con `sudo`). Es idempotente y solo se activa bajo demanda.

### 3.3 Compatibilidad con Python

`build-simple-cdd` comienza con `#!/usr/bin/env python3`. Debian/Ubuntu instalan sus
módulos de Python en `/usr/lib/python3/dist-packages`, que **no** está en la ruta de
búsqueda de un Python de Homebrew/pyenv/conda. El síntoma es:

```
ModuleNotFoundError: No module named 'simple_cdd'
```

`ensure_system_python()` comprueba `python3 -c 'import simple_cdd'`. Si falla pero
`/usr/bin/python3` puede importarlo, antepone `/usr/bin` a `PATH` y reinicia el hash de
comandos. Es transparente y solo afecta a la compilación.

### 3.4 Compatibilidad con GnuPG

`simple-cdd` valida el keyring del archivo con:

```
gpg --batch --no-default-keyring --keyring /usr/share/keyrings/kali-archive-keyring.gpg --list-keys --with-colons
```

GnuPG ≥ 2.4 (Debian 13+, Ubuntu 24.04+) activa `keyboxd` por defecto, que ignora
`--keyring` y aborta con:

```
gpg: Note: Specified keyrings are ignored due to option "use-keyboxd"
gpg: keydb_search_first failed: Argumento inválido
```

`build.sh` exporta un `GNUPGHOME` limpio (`simple-cdd/tmp/gnupg`, modo `0700`) para la
compilación, lo que evita el `~/.gnupg/common.conf` del usuario y vuelve a permitir la
validación del keyring.

### 3.5 Otras dependencias del anfitrión

| Herramienta        | Usada por                        |
| ------------------ | -------------------------------- |
| `cpio`             | reconstrucción del initrd netinst |
| `mtools` (`mcopy`) | imágenes de arranque FAT/EFI     |
| `dosfstools`       | `mkfs.msdos` para la imagen EFI  |
| `xorriso`          | masterización de la ISO          |
| `reprepro`         | mirror local de paquetes de la ISO |
| `wget`, `gzip`     | descarga de mirrors/índices      |
| `sha512sum`, `find`| sumas de verificación y listado  |

### 3.6 Compatibilidad con xorriso (Jigdo Template Extraction)

El `Makefile` de `debian-cd` activa `-checksum_algorithm_iso` por defecto:

```
export MKISOFS_OPTS=-as mkisofs -r -checksum_algorithm_iso sha256,sha512
```

Esa opción es una función de **Jigdo Template Extraction (libjte)**. El `xorriso` de
Kali está compilado con ella, pero el de Ubuntu no (su `xorriso` sólo depende de
`libisoburn1t64`, y `libjte2` ni siquiera está en los repositorios de Ubuntu). En un
anfitrión así, el paso `make images` aborta con:

```
xorriso : FAILURE : Jigdo Template Extraction was not enabled at compile time
xorriso : aborting : -abort_on 'FAILURE' encountered 'FAILURE'
make: *** [Makefile:494: images] Error 5
```

`xorriso_supports_jte()` ejecuta una prueba descartable contra un directorio temporal.
Si falla, `build.sh` edita el `simple-cdd/debian-cd/Makefile` copiado y elimina
`-checksum_algorithm_iso ...` de `MKISOFS_OPTS`. La ISO resultante sigue siendo
totalmente arrancable; sólo se omiten las sumas de verificación extra opcionales. En
anfitriones con un `xorriso` compilado con `libjte` (Kali) la opción se deja intacta.

---

## 4. Estructura del repositorio

| Ruta                              | Propósito                                                               |
| --------------------------------- | ----------------------------------------------------------------------- |
| `build.sh`                        | Punto de entrada y orquestación                                         |
| `build-in-container.sh`           | Envoltorio de contenedor con ajuste de capacidades                      |
| `Dockerfile`                      | Imagen de compilación basada en Debian                                  |
| `kali-config/common/`             | Recursos compartidos de debian-cd (tema GRUB, splash)                   |
| `kali-config/installer-<variant>/packages` | Listas de paquetes por variante                               |
| `simple-cdd/simple-cdd.conf`      | Configuración de simple-cdd (mirror, componentes, kernel, hooks, ...)   |
| `simple-cdd/profiles/kali.preseed`| Preselección debconf del instalador                                     |
| `simple-cdd/profiles/kali.postinst`| Personalización posterior a la instalación                            |
| `simple-cdd/profiles/default.*`   | Valores por defecto de simple-cdd (udebs, paquetes, preseed)            |
| `simple-cdd/disc-end-hook`        | Personalización/rebranding final del árbol ISO + `md5sum.txt`           |
| `simple-cdd/local_packages/`      | Archivos `.deb` incrustados en la ISO (si existen)                      |
| `packaging/build-release.sh`      | Genera los artefactos `.zip` + `.deb` de la release                     |
| `docs/`                           | Esta guía (EN/ES)                                                       |

---

## 5. Pipeline de compilación, paso a paso

### 5.1 Análisis y normalización de argumentos

- Acepta `--flag=valor`, `--flag valor` y flags cortos (`-a`, `-b`, ...).
- `ARCH` se normaliza (`x86_64`→`amd64`, `aarch64`→`arm64`, `i686`→`i386`, ...).
- `BRANCH` acepta `kali-last-release` como alias de `kali-last-snapshot`.
- `BUILD_MIRROR` recibe una `/` final; a `OUT_DIR` se le quita la `/` final.
- `PACKAGES` se separa por comas/espacios, se deduplica y se ordena.
- `VERSION` por defecto es la rama sin el prefijo `kali-` (`rolling`, `dev`,
  `last_snapshot`) y no puede contener espacios ni `/` (se usa en el nombre de la ISO).
- Patrón de nombre: `kali-linux-<version>-installer-<variant>-<arch>[-<version-kali>].iso`
  (la variante `default` se omite del nombre; `<version-kali>` es la versión de Kali
  incluida en el mirror, resuelta desde el paquete `base-files`, p. ej. `2026.3.1`;
  si no está disponible se usa el `VERSION_ID` del `/etc/os-release` del anfitrión
  (p. ej. `26.04`), y se omite en caso contrario).
  (la variante `default` se omite del nombre).

### 5.2 Comprobaciones del anfitrión y detección de proxy

`check_os()` ejecuta las comprobaciones de distro/paquetes/Python de la sección 3.
Si se usa el mirror por defecto y `http_proxy` no está definido,
`detect_apt_caching_proxy()` comprueba:

1. `apt-config dump Acquire::http::Proxy`
2. sondas TCP a `localhost:3142` (apt-cacher-ng) y `localhost:8000`
   (squid-deb-proxy)

Si lo encuentra, exporta `http_proxy` para que lo usen tanto `wget` como `reprepro`.
Pasar un `--mirror` personalizado desactiva la detección, igual que `http_proxy=` (vacío).

### 5.3 `create_image()` — el núcleo

1. **Etapa 1 — limpieza**: elimina `simple-cdd/tmp`, `simple-cdd/debian-cd`,
   `simple-cdd/images`, los archivos de perfil generados y restaura `kali.preseed`
   desde su copia prístina (si la compilación lo parcheó).
2. **Etapa 2 — configuración**:
   - `cp -aT /usr/share/debian-cd simple-cdd/debian-cd`
     (copia desechable por compilación; la del sistema nunca se modifica).
   - Sobrescribe `data/<branch>/grub-theme.in` con
     `kali-config/common/bootloaders/grub-pc/grub-theme.in` (mismo tema que las imágenes
     live; solución al bug #1003927 de Debian).
   - Elimina la exclusión de `686-pae` en `data/<branch>/exclude-udebs-i386`
     (Kali cambió el valor por defecto de i386 a `686-pae`).
   - Escribe `simple-cdd/profiles/kali.downloads` desde
     `kali-config/installer-<variant>/packages` (sin comentarios).
   - Añade los paquetes del usuario (`-P/--packages`) a `kali.packages`, y `tasksel`
     a `kali.downloads` (requerido por debian-cd).
   - Si `--hostname` es distinto de `kali`:
     - parchea `kali.preseed` (`netcfg/get_hostname`);
     - para `netinst`, descarga `linux` + `initrd.gz` de netboot, inyecta el hostname
       en `preseed.cfg` dentro del initrd y publica ambos junto a la ISO como
       `*.netboot-linux` / `*.netboot-initrd.gz`.
   - Para `arm64`, añade `grub-efi-arm64` a las descargas (GRUB es el único gestor de
     arranque soportado allí).
3. **Etapa 3 — compilación**:
   - `build-simple-cdd --verbose --debug --force-root --conf simple-cdd.conf
     --dist <branch> --debian-mirror <mirror> --profiles ... --auto-profiles ...`
   - `simple-cdd` descarga paquetes, construye el repositorio local y llama a `debian-cd`.
4. **Final**: mueve `simple-cdd/images/kali-*.iso` a `${OUT_DIR}/${OUT_FILENAME}`.

### 5.4 Tipo de disco por variante

| Variante     | `DISKTYPE` | Perfiles                        | Notas                               |
| ------------ | ---------- | ------------------------------- | ----------------------------------- |
| `default`    | `BD`       | `kali offline`                  | Instalador completo, XFCE/GNOME/KDE |
| `everything` | `BD`       | `kali offline`                  | Todas las herramientas en el disco  |
| `netinst`    | `NETINST`  | `kali`                          | Instalación por red, `STICK1GB`     |
| `purple`     | `BD`       | `kali kali-purple offline`      | Tema/herramientas Kali Purple       |

### 5.5 Perfiles y preseed

`simple-cdd/simple-cdd.conf` define el mirror, componentes, keyring, paquetes de kernel
(`linux-image-686-pae` para i386, `linux-image-arm64`/`linux-image-armmp` para ARM),
`KERNEL_PARAMS`, el `DISC_END_HOOK` y el directorio `local_packages`.

`simple-cdd/profiles/kali.preseed` desactiva la cuenta root, selecciona el mirror de
Kali, habilita contrib/non-free/non-free-firmware, desactiva repositorios de
actualizaciones/seguridad y responde a varias preguntas debconf de paquetes. Se restaura
tras cada compilación si fue parcheado para un hostname personalizado.

`simple-cdd/disc-end-hook` se ejecuta al final de cada disco:

- copia el tema/splash de GRUB al árbol del disco;
- rebrandea "Debian" → "Kali" en los menús isolinux/GRUB;
- elimina el cargador de Windows y la documentación de Debian;
- reescribe `README.txt`/`README.html`;
- renombra `kali-last-snapshot` → `kali-rolling` en compilaciones last-snapshot;
- regenera `md5sum.txt` tras las modificaciones.

---

## 6. Flags y variables de entorno

| Flag                        | Variable       | Por defecto                 |
| --------------------------- | -------------- | --------------------------- |
| `-a, --arch`                | `ARCH`         | `amd64`                     |
| `-b, --branch`              | `BRANCH`       | `kali-rolling`              |
| `-i, --install-deps`        | `INSTALL_DEPS` | `false`                     |
| `-k, --keep`                | `KEEP`         | `false`                     |
| `-m, --mirror`              | `BUILD_MIRROR` | `http://http.kali.org/kali` |
| `-o, --output`              | `OUT_DIR`      | `$PWD/output`               |
| `-v, --variant`             | `VARIANT`      | `default`                   |
| `-x, --version`             | `VERSION`      | derivado de la rama         |
| `-H, --hostname`            | `KALI_HOSTNAME`| `kali`                      |
| `-P, --packages`            | `PACKAGES`     | (vacío)                     |
| `-h, --help`                | —              | —                           |

`DEBUG=1` activa el trazado detallado; `http_proxy` anula la detección de proxy.

---

## 7. Compilación en contenedor

`build-in-container.sh`:

- elige `podman` si está disponible; si no, `docker` (`CONTAINER=` lo fuerza);
- construye `kali-build/kali-installer` desde `./Dockerfile` si no existe
  (`--force` la reconstruye);
- monta el repositorio en `/build` y define `--workdir /build`;
- pasa `HOST_UID`/`HOST_GID` para que `cleanup_perms()` devuelva `OUT_DIR` al usuario;
- reenvía `OUT_DIR` (montado) y `DEBUG`;
- se ejecuta con `--network host` (necesario para proxies de caché locales y mirrors LAN);
- elimina **todas** las capacidades y reañade solo `CHOWN`, `DAC_OVERRIDE`, `SETGID` y
  `SETUID` (cada una con un comentario que explica el fallo observado);
- usa `--log-driver none` con podman para no llenar el journal.

Dentro del contenedor, `/build/build.sh` se ejecuta exactamente igual que en el anfitrión.

---

## 8. Artefactos y verificación

Archivos escritos en `${OUT_DIR}`:

| Archivo                                | Contenido                                     |
| -------------------------------------- | --------------------------------------------- |
| `kali-linux-...-<arch>.iso`            | ISO del instalador híbrida                    |
| `kali-linux-...-<arch>.iso.sha512sum`  | Suma SHA-512                                  |
| `kali-linux-...-<arch>.iso.log`        | Log completo de la compilación (`tee`)        |
| `*.netboot-linux`, `*.netboot-initrd.gz` | Solo con `netinst` + hostname no predeterminado |
| `*.build-debian-cd_<date>.log`         | Con `DEBUG=1`, el log de debian-cd            |

Verificación rápida:

```console
$ sha512sum -c output/kali-linux-*-installer-*.iso.sha512sum   # ejecutar dentro de output/
$ file output/kali-linux-*-installer-*.iso                     # ISO 9660 ... hybrid
$ xorriso -indev output/kali-linux-*-installer-*.iso -report_el_torito plain
```

Prueba de arranque (KVM):

```console
$ qemu-system-x86_64 -cdrom output/kali-linux-rolling-installer-amd64.iso \
    -enable-kvm -cpu host -m 4096 -smp 4
```

---

## 9. Resolución de problemas

| Síntoma | Causa | Solución |
| ------- | ----- | -------- |
| `ERROR: Non Debian-based OS` | El anfitrión no deriva de Debian | Usa Kali/Debian/Ubuntu |
| `You need debian-cd (>= 3.2.1+kali1)` | Paquete ausente/antiguo | `sudo ./build.sh --install-deps ...` |
| `debian-cd is missing Kali's data (...)` | `debian-cd` de Debian/Ubuntu | Instala el de Kali (`--install-deps`) |
| `ModuleNotFoundError: No module named 'simple_cdd'` | `python3` de terceros primero en `PATH` | Se resuelve solo; si persiste: `PATH=/usr/bin:$PATH` |
| `gpg: keydb_search_first failed` | `keyboxd` de GnuPG ignora `--keyring` | Se resuelve con un `GNUPGHOME` privado; si persiste, quita `use-keyboxd` de `~/.gnupg/common.conf` |
| `xorriso : FAILURE : Jigdo Template Extraction was not enabled` | El `xorriso` del anfitrión se compiló sin `libjte` (p. ej. Ubuntu) | Se resuelve automáticamente (se elimina la opción); instala un `xorriso` con `libjte` para conservar las sumas |
| `cpio: command not found` / `mcopy: command not found` / `xorriso: not found` | Faltan herramientas | `--install-deps` |
| La compilación se detiene al buscar `installer-i386` | `kali-rolling` ya no publica d-i para i386 | Usa un mirror con d-i i386 (snapshot/local) |
| `ERROR: ... (status 1)` sin detalle | Falló un subcomando | Repite con `DEBUG=1 --keep` y revisa el log |
| Errores de permisos en `OUT_DIR` | Se ejecutó con `sudo` | `cleanup_perms()` suele arreglarlo; revisa `SUDO_UID`/`HOST_UID` |
| Estado obsoleto tras una compilación interrumpida | Corte a mitad de ejecución | El trap `INT/TERM` limpia; si no, borra `simple-cdd/{tmp,debian-cd,images}` |

---

## 10. Ingeniería de releases

`packaging/build-release.sh <version>` genera en `dist/`:

- `kali-installer-i386ver_<version>.zip` — `git archive` del árbol etiquetado/de trabajo
- `kali-installer-i386ver_<version>_all.deb` — paquete `dpkg-deb` con:
  - `Package: kali-installer-i386ver`
  - `Architecture: all`
  - `Depends: bash, simple-cdd, debian-cd, cpio, mtools, dosfstools, xorriso, wget, ca-certificates, reprepro`
  - archivos en `/usr/share/kali-installer-i386ver/`
  - `/usr/bin/kali-installer-i386ver` → `build.sh`

Publicación en GitLab (ejemplo, con un token de alcance `api`):

```console
$ VERSION=2026.10-i386
$ TAG=$VERSION
$ BASE=https://gitlab.com/api/v4/projects/<project-id>
$ curl --header "PRIVATE-TOKEN: <token>" "$BASE/packages/generic/kali-installer-i386ver/$VERSION/<asset>" --upload-file <asset>
$ curl --header "PRIVATE-TOKEN: <token>" --data "name=$TAG&tag_name=$TAG&ref=<branch>" "$BASE/releases"
$ curl --header "PRIVATE-TOKEN: <token>" --data "name=zip&url=<package-url>" "$BASE/releases/$TAG/assets/links"
```

Nota de seguridad: nunca hagas commit de tokens. Usa un token de proyecto dedicado con
el mínimo alcance, rótalo tras su uso y evita dejarlo en el historial del shell.

---

## 11. Integración continua

`.gitlab-ci.yml` define:

- **shellcheck** — ejecuta `bash -n` sobre ambos scripts y `shellcheck` sobre cada
  archivo rastreado con shebang de shell; **cualquier** aviso hace fallar el job.
- **yamllint** — valida los archivos YAML.
- **hadolint** — valida `Dockerfile*` (solo cuando cambia).
- **build-latest** — construye y publica la imagen del contenedor en el registro del
  proyecto (rama por defecto/agenda/manual).

Ejecuta el mismo lint en local antes de publicar:

```console
$ bash -n build.sh build-in-container.sh packaging/build-release.sh
$ shellcheck build.sh build-in-container.sh packaging/build-release.sh
```

---

## 12. Consideraciones de seguridad

- `build.sh` copia el `debian-cd` del sistema al repositorio y nunca lo modifica.
- La compilación se ejecuta como root en el contenedor con un conjunto mínimo de
  capacidades; en el anfitrión, `build.sh` avisa si se ejecuta como root pero sigue
  funcionando (algunos pasos de debian-cd lo necesitan).
- La verificación del keyring del archivo depende de `gpg`; el `GNUPGHOME` privado evita
  la configuración del usuario, pero no cambia la semántica de confianza de las claves.
- Los tokens de release deben tener alcance limitado y rotarse; véase la sección 10.
