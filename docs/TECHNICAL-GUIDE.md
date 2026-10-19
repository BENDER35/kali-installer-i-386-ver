# Technical Guide — Kali Installer Build Script (fork with i386 support)

This document explains how the installer images are produced, how the scripts are
structured, and how to operate, debug and release this fork on Kali, Debian and Ubuntu.

- English: this file
- Español: [`GUIA-TECNICA.md`](./GUIA-TECNICA.md)
- User-facing docs: [`../README.md`](../README.md) / [`../README.es.md`](../README.es.md)

---

## 1. Scope of this fork

Upstream Kali dropped 32-bit installer images in commit `2e3b683` ("Drop last remnants
i386 support"). This fork is based on the last commit that still supports i386
(`1d4f1f5`, "Tweak OUT_FILENAME") and preserves:

- `i386` in `SUPPORTED_ARCHITECTURES`
- the `686-pae` kernel/udeb handling in `simple-cdd/simple-cdd.conf`
- the `exclude-udebs-i386` tweak in `build.sh`

On top of that, this fork adds:

- host support for **Debian** and **Ubuntu** (not just Kali)
- `--install-deps` to bootstrap the toolchain on non-Kali hosts
- compatibility fixes for modern GnuPG (`keyboxd`) and third-party Python installs
- English/Spanish documentation and reproducible release packaging

---

## 2. Architecture overview

```
./build.sh
   │  parses flags, validates host, detects proxies
   │
   ├─ copies /usr/share/debian-cd  ->  simple-cdd/debian-cd   (per-build, disposable)
   ├─ patches the debian-cd data tree (grub theme, i386 udebs)
   ├─ materialises kali-config/installer-<variant>/packages
   │     -> simple-cdd/profiles/kali.downloads
   │     -> simple-cdd/profiles/kali.packages   (only with -P/--packages)
   │
   └─ build-simple-cdd  (Python, from the `simple-cdd` package)
         │  reads simple-cdd/simple-cdd.conf + simple-cdd/profiles/*
         │  mirrors the required .deb/.udeb files with `reprepro`/`wget`
         │
         └─ debian-cd  (Perl/shell, from /usr/share/debian-cd)
               │  builds the disc tree under simple-cdd/tmp/
               │  runs simple-cdd/disc-end-hook at the end of each disc
               └─ xorriso / mtools / dosfstools
                     └─ simple-cdd/images/kali-*.iso
                           └─ moved to ${OUT_DIR}/${OUT_FILENAME}
```

The final ISO is a **hybrid image**: BIOS + UEFI bootable, writable to optical media or
a USB stick with `dd`. It contains a mini Debian installer (debian-installer) plus a
local APT repository with the packages selected for the variant.

---

## 3. Host requirements and compatibility

### 3.1 Supported hosts

`build.sh` calls `detect_distro()`, which normalises `/etc/os-release` to
`kali`, `debian`, `ubuntu` or `other` (derivatives are resolved through `ID_LIKE`).
Any host with `ID_LIKE=debian` is accepted; a host without `/etc/debian_version` is
rejected with `Non Debian-based OS`.

Required package versions (checked by `require_package()`):

| Package      | Minimum        | Why                                                              |
| ------------ | -------------- | ---------------------------------------------------------------- |
| `debian-cd`  | `3.2.1+kali1`  | Kali's patched fork, ships `data/kali-rolling/`                  |
| `simple-cdd` | `0.6.10`       | `--auto-profiles`, `--debian-mirror` and modern Python 3 support |

Additionally, `check_os()` requires the directory
`/usr/share/debian-cd/data/kali-rolling` to exist. Debian's and Ubuntu's stock
`debian-cd` does **not** ship it, so Kali's package is mandatory on non-Kali hosts.

### 3.2 Dependency bootstrap: `--install-deps`

`install_deps()` performs:

1. `apt-get update`
2. install of `ca-certificates wget gzip cpio mtools dosfstools xorriso reprepro`
3. on Kali: `apt-get install simple-cdd debian-cd kali-archive-keyring`
4. on Debian/Ubuntu: downloads the three packages from the Kali mirror
   (`kali-archive-keyring`, `simple-cdd`, `debian-cd`), verifies their SHA256 from
   `dists/kali-rolling/main/binary-amd64/Packages.gz`, and installs them with
   `apt-get install ./*.deb` so dependencies are resolved by apt.

It must run as root (or with `sudo`). It is idempotent and is only triggered on demand.

### 3.3 Python compatibility

`build-simple-cdd` starts with `#!/usr/bin/env python3`. Debian/Ubuntu install their
Python modules into `/usr/lib/python3/dist-packages`, which is **not** on the search
path of a Homebrew/pyenv/conda Python. The symptom is:

```
ModuleNotFoundError: No module named 'simple_cdd'
```

`ensure_system_python()` probes `python3 -c 'import simple_cdd'`. If that fails but
`/usr/bin/python3` can import it, `/usr/bin` is prepended to `PATH` and the command
hash is reset. This is transparent and only affects the build.

### 3.4 GnuPG compatibility

`simple-cdd` validates the archive keyring with:

```
gpg --batch --no-default-keyring --keyring /usr/share/keyrings/kali-archive-keyring.gpg --list-keys --with-colons
```

GnuPG ≥ 2.4 (Debian 13+, Ubuntu 24.04+) enables `keyboxd` by default, which ignores
`--keyring` and aborts with:

```
gpg: Note: Specified keyrings are ignored due to option "use-keyboxd"
gpg: keydb_search_first failed: Argumento inválido
```

`build.sh` exports a pristine `GNUPGHOME` (`simple-cdd/tmp/gnupg`, mode `0700`) for the
build, which sidesteps the user's `~/.gnupg/common.conf` and makes keyring validation
work again.

### 3.5 Other host dependencies

| Tool              | Used by                          |
| ----------------- | -------------------------------- |
| `cpio`            | rebuilding the netinst initrd    |
| `mtools` (`mcopy`) | FAT/EFI boot images             |
| `dosfstools`      | `mkfs.msdos` for the EFI image   |
| `xorriso`         | ISO mastering                    |
| `reprepro`        | local mirror of the ISO packages |
| `wget`, `gzip`    | mirror/index downloads           |
| `sha512sum`, `find` | checksums and artifact listing |

### 3.6 xorriso compatibility (Jigdo Template Extraction)

Kali's `debian-cd` `Makefile` enables `-checksum_algorithm_iso` by default:

```
export MKISOFS_OPTS=-as mkisofs -r -checksum_algorithm_iso sha256,sha512
```

That option is a **Jigdo Template Extraction (libjte)** feature. Kali's `xorriso` is
built with it, but Ubuntu's is not (its `xorriso` only depends on `libisoburn1t64`,
and `libjte2` is not even available in Ubuntu's repositories). On such a host the
`make images` step aborts with:

```
xorriso : FAILURE : Jigdo Template Extraction was not enabled at compile time
xorriso : aborting : -abort_on 'FAILURE' encountered 'FAILURE'
make: *** [Makefile:494: images] Error 5
```

`xorriso_supports_jte()` runs a throwaway probe against a temporary directory. If it
fails, `build.sh` edits the copied `simple-cdd/debian-cd/Makefile` and drops
`-checksum_algorithm_iso ...` from `MKISOFS_OPTS`. The resulting ISO is still fully
bootable; only the optional extra checksums are omitted. On hosts with a
`libjte`-enabled `xorriso` (Kali) the flag is left untouched.

---

## 4. Repository layout

| Path                              | Purpose                                                                 |
| --------------------------------- | ----------------------------------------------------------------------- |
| `build.sh`                        | Main entrypoint and orchestration                                      |
| `build-in-container.sh`           | Container wrapper with capability tuning                               |
| `Dockerfile`                      | Debian-based build-helper image                                        |
| `kali-config/common/`             | Shared debian-cd assets (GRUB theme, splash)                           |
| `kali-config/installer-<variant>/packages` | Package lists per variant                                     |
| `simple-cdd/simple-cdd.conf`      | simple-cdd configuration (mirror, components, kernel, hooks, ...)      |
| `simple-cdd/profiles/kali.preseed`| debconf preseeding for the installer                                   |
| `simple-cdd/profiles/kali.postinst`| Post-install customisation                                            |
| `simple-cdd/profiles/default.*`   | simple-cdd defaults (udebs, packages, preseed)                         |
| `simple-cdd/disc-end-hook`        | Final ISO tree customisation/rebranding + `md5sum.txt`                 |
| `simple-cdd/local_packages/`      | `.deb` files embedded into the ISO (if present)                        |
| `packaging/build-release.sh`      | Builds the `.zip` + `.deb` release assets                              |
| `docs/`                           | This guide (EN/ES)                                                     |

---

## 5. Build pipeline, step by step

### 5.1 Argument parsing and normalisation

- Accepts `--flag=value`, `--flag value`, short flags (`-a`, `-b`, ...).
- `ARCH` is normalised (`x86_64`→`amd64`, `aarch64`→`arm64`, `i686`→`i386`, ...).
- `BRANCH` accepts `kali-last-release` as an alias of `kali-last-snapshot`.
- `BUILD_MIRROR` gets a trailing `/`; `OUT_DIR` loses a trailing `/`.
- `PACKAGES` is comma/space split, deduplicated and sorted.
- `VERSION` defaults to the branch without the `kali-` prefix (`rolling`, `dev`,
  `last_snapshot`) and must not contain spaces or `/` (it is used in the ISO filename).
- `KFILENAME` pattern: `kali-linux-<version>-installer-<variant>-<arch>[-<kali-version>].iso`
  (the `default` variant is omitted from the name; `<kali-version>` is the Kali
  version shipped in the mirror, resolved from the `base-files` package, e.g.
  `2026.3.1`; falls back to the build host's `VERSION_ID` from `/etc/os-release`
  (e.g. `26.04`) when unavailable, and is omitted otherwise).

### 5.2 Host checks and proxy detection

`check_os()` runs the distro/package/Python checks described in section 3.
If the default mirror is used and `http_proxy` is not set, `detect_apt_caching_proxy()`
checks:

1. `apt-config dump Acquire::http::Proxy`
2. TCP probes on `localhost:3142` (apt-cacher-ng) and `localhost:8000`
   (squid-deb-proxy)

When found, `http_proxy` is exported so both `wget` and `reprepro` use it.
Passing a custom `--mirror` disables detection, as does `http_proxy=` (empty).

### 5.3 `create_image()` — the core

1. **Stage 1 — cleanup**: removes `simple-cdd/tmp`, `simple-cdd/debian-cd`,
   `simple-cdd/images`, generated profile files and restores `kali.preseed` from its
   pristine copy (if the build patched it).
2. **Stage 2 — configuration**:
   - `cp -aT /usr/share/debian-cd simple-cdd/debian-cd`
     (a disposable per-build copy; the system copy is never modified).
   - Overwrites `data/<branch>/grub-theme.in` with
     `kali-config/common/bootloaders/grub-pc/grub-theme.in` (same theme as live images;
     workaround for Debian bug #1003927).
   - Removes the `686-pae` exclusion from `data/<branch>/exclude-udebs-i386`
     (Kali changed the i386 default to `686-pae`).
   - Writes `simple-cdd/profiles/kali.downloads` from
     `kali-config/installer-<variant>/packages` (comments stripped).
   - Appends user packages (`-P/--packages`) to `kali.packages`, and `tasksel` to
     `kali.downloads` (required by debian-cd).
   - If `--hostname` differs from `kali`:
     - patches `kali.preseed` (`netcfg/get_hostname`);
     - for `netinst`, downloads the netboot `linux` + `initrd.gz`, injects the hostname
       into `preseed.cfg` inside the initrd and republishes them next to the ISO as
       `*.netboot-linux` / `*.netboot-initrd.gz`.
   - For `arm64`, adds `grub-efi-arm64` to the downloads (GRUB is the only supported
     bootloader there).
3. **Stage 3 — build**:
   - `build-simple-cdd --verbose --debug --force-root --conf simple-cdd.conf
     --dist <branch> --debian-mirror <mirror> --profiles ... --auto-profiles ...`
   - `simple-cdd` downloads packages, builds the local repository, then calls `debian-cd`.
4. **Finish**: moves `simple-cdd/images/kali-*.iso` to
   `${OUT_DIR}/${OUT_FILENAME}`.

### 5.4 Disc type per variant

| Variant      | `DISKTYPE` | Profiles                        | Notes                              |
| ------------ | ---------- | ------------------------------- | ---------------------------------- |
| `default`    | `BD`       | `kali offline`                  | Full installer, XFCE/GNOME/KDE     |
| `everything` | `BD`       | `kali offline`                  | Every tool on the disc             |
| `netinst`    | `NETINST`  | `kali`                          | Network install, `STICK1GB` forcing |
| `purple`     | `BD`       | `kali kali-purple offline`      | Kali Purple theme/tools            |

### 5.5 Profiles and preseed

`simple-cdd/simple-cdd.conf` defines the mirror, components, keyring, kernel packages
(`linux-image-686-pae` for i386, `linux-image-arm64`/`linux-image-armmp` for ARM),
`KERNEL_PARAMS`, the `DISC_END_HOOK`, and the `local_packages` directory.

`simple-cdd/profiles/kali.preseed` disables the root account, selects the Kali mirror,
enables contrib/non-free/non-free-firmware, disables update/security repositories and
answers a number of package debconf questions. It is restored after each build if it was
patched for a custom hostname.

`simple-cdd/disc-end-hook` runs at the end of every disc:

- copies the GRUB theme/splash into the disc tree;
- rebrands "Debian" → "Kali" in isolinux/GRUB menus;
- removes the Windows loader and Debian documentation;
- rewrites `README.txt`/`README.html`;
- renames `kali-last-snapshot` → `kali-rolling` on last-snapshot builds;
- regenerates `md5sum.txt` after modifications.

---

## 6. Flags and environment variables

| Flag                        | Env var        | Default                     |
| --------------------------- | -------------- | --------------------------- |
| `-a, --arch`                | `ARCH`         | `amd64`                     |
| `-b, --branch`              | `BRANCH`       | `kali-rolling`              |
| `-i, --install-deps`        | `INSTALL_DEPS` | `false`                     |
| `-k, --keep`                | `KEEP`         | `false`                     |
| `-m, --mirror`              | `BUILD_MIRROR` | `http://http.kali.org/kali` |
| `-o, --output`              | `OUT_DIR`      | `$PWD/output`               |
| `-v, --variant`             | `VARIANT`      | `default`                   |
| `-x, --version`             | `VERSION`      | branch-derived              |
| `-H, --hostname`            | `KALI_HOSTNAME`| `kali`                      |
| `-P, --packages`            | `PACKAGES`     | (empty)                     |
| `-h, --help`                | —              | —                           |

`DEBUG=1` enables verbose tracing; `http_proxy` overrides proxy detection.

---

## 7. Container builds

`build-in-container.sh`:

- picks `podman` if available, else `docker` (`CONTAINER=` overrides);
- builds `kali-build/kali-installer` from `./Dockerfile` unless it already exists
  (`--force` rebuilds);
- bind-mounts the repository at `/build`, sets `--workdir /build`;
- passes `HOST_UID`/`HOST_GID` so `cleanup_perms()` can return `OUT_DIR` to the caller;
- forwards `OUT_DIR` (bind-mounted) and `DEBUG`;
- runs with `--network host` (needed for local caching proxies and LAN mirrors);
- drops **all** capabilities and adds back only `CHOWN`, `DAC_OVERRIDE`, `SETGID`,
  `SETUID` (each with a comment explaining the observed failure);
- uses `--log-driver none` with podman to keep stdout out of the journal.

Inside the container, `/build/build.sh` runs exactly as on the host.

---

## 8. Outputs and verification

Artifacts written to `${OUT_DIR}`:

| File                                   | Content                                    |
| -------------------------------------- | ------------------------------------------ |
| `kali-linux-...-<arch>.iso`            | Hybrid installer ISO                       |
| `kali-linux-...-<arch>.iso.sha512sum`  | SHA-512 checksum                           |
| `kali-linux-...-<arch>.iso.log`        | Full build log (`tee`)                     |
| `*.netboot-linux`, `*.netboot-initrd.gz` | Only with `netinst` + non-default hostname |
| `*.build-debian-cd_<date>.log`         | With `DEBUG=1`, the debian-cd log          |

Quick verification:

```console
$ sha512sum -c output/kali-linux-*-installer-*.iso.sha512sum   # run inside output/
$ file output/kali-linux-*-installer-*.iso                     # ISO 9660 ... hybrid
$ xorriso -indev output/kali-linux-*-installer-*.iso -report_el_torito plain
```

Boot test (KVM):

```console
$ qemu-system-x86_64 -cdrom output/kali-linux-rolling-installer-amd64.iso \
    -enable-kvm -cpu host -m 4096 -smp 4
```

---

## 9. Troubleshooting

| Symptom | Cause | Fix |
| ------- | ----- | --- |
| `ERROR: Non Debian-based OS` | Host is not Debian-derived | Use Kali/Debian/Ubuntu |
| `You need debian-cd (>= 3.2.1+kali1)` | Missing/too old package | `sudo ./build.sh --install-deps ...` |
| `debian-cd is missing Kali's data (...)` | Debian/Ubuntu stock `debian-cd` installed | Install Kali's `debian-cd` (`--install-deps`) |
| `ModuleNotFoundError: No module named 'simple_cdd'` | Third-party `python3` first in `PATH` | Handled automatically; otherwise `PATH=/usr/bin:$PATH` |
| `gpg: keydb_search_first failed` | GnuPG `keyboxd` ignores `--keyring` | Handled via a private `GNUPGHOME`; if it persists, remove `use-keyboxd` from `~/.gnupg/common.conf` |
| `xorriso : FAILURE : Jigdo Template Extraction was not enabled` | Host `xorriso` was built without `libjte` (e.g. Ubuntu) | Handled automatically (the flag is dropped); install a `libjte`-enabled `xorriso` to keep the extra checksums |
| `cpio: command not found` / `mcopy: command not found` / `xorriso: not found` | Missing tools | `--install-deps` |
| Build stops fetching `installer-i386` | `kali-rolling` no longer publishes i386 d-i images | Use a mirror with i386 d-i (snapshot/local) |
| `ERROR: ... (status 1)` with no detail | Sub-command failed | Re-run with `DEBUG=1 --keep` and inspect the log |
| Permission errors on `OUT_DIR` | Ran with `sudo` | `cleanup_perms()` normally fixes it; check `SUDO_UID`/`HOST_UID` |
| Stale state after an interrupted build | Interrupted mid-run | The `INT/TERM` trap runs cleanup; otherwise delete `simple-cdd/{tmp,debian-cd,images}` |

---

## 10. Release engineering

`packaging/build-release.sh <version>` produces in `dist/`:

- `kali-installer-i386ver_<version>.zip` — `git archive` of the tagged/working tree
- `kali-installer-i386ver_<version>_all.deb` — `dpkg-deb` package with:
  - `Package: kali-installer-i386ver`
  - `Architecture: all`
  - `Depends: bash, simple-cdd, debian-cd, cpio, mtools, dosfstools, xorriso, wget, ca-certificates, reprepro`
  - files under `/usr/share/kali-installer-i386ver/`
  - `/usr/bin/kali-installer-i386ver` → `build.sh`

Publishing to GitLab (example, using a token with `api` scope):

```console
$ VERSION=2026.10-i386
$ TAG=$VERSION
$ BASE=https://gitlab.com/api/v4/projects/<project-id>
$ curl --header "PRIVATE-TOKEN: <token>" "$BASE/packages/generic/kali-installer-i386ver/$VERSION/<asset>" --upload-file <asset>
$ curl --header "PRIVATE-TOKEN: <token>" --data "name=$TAG&tag_name=$TAG&ref=<branch>" "$BASE/releases"
$ curl --header "PRIVATE-TOKEN: <token>" --data "name=zip&url=<package-url>" "$BASE/releases/$TAG/assets/links"
```

Security note: never commit tokens. Prefer a dedicated project access token with the
minimum scope, rotate it after use, and keep it out of shell history when possible.

---

## 11. Continuous integration

`.gitlab-ci.yml` defines:

- **shellcheck** — runs `bash -n` on both scripts and `shellcheck` on every tracked
  file with a shell shebang; **any** finding fails the job.
- **yamllint** — lints YAML files.
- **hadolint** — lints `Dockerfile*` (only when it changes).
- **build-latest** — builds and pushes the container image to the project registry
  (default branch/schedule/manual).

Run the same lint locally before pushing:

```console
$ bash -n build.sh build-in-container.sh packaging/build-release.sh
$ shellcheck build.sh build-in-container.sh packaging/build-release.sh
```

---

## 12. Security considerations

- `build.sh` copies the system `debian-cd` into the repository and never modifies it.
- The build runs as root in the container with a minimal capability set; on the host,
  `build.sh` warns if run as root but still works (some debian-cd steps need it).
- Archive keyring verification depends on `gpg`; the private `GNUPGHOME` avoids
  user-specific configuration but does not change key trust semantics.
- Release tokens should be scoped and rotated; see section 10.
