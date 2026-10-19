#!/usr/bin/env bash
#
# Build the release artifacts for this repository: a source .zip and a .deb
#
# Usage:
#   $ ./packaging/build-release.sh [VERSION]
#
# Output:
#   dist/kali-installer-i386ver_<VERSION>.zip
#   dist/kali-installer-i386ver_<DEB_VERSION>_all.deb
#

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

#
## Environment
#

set -euEo pipefail
trap 'echo "ERROR: ${BASH_SOURCE[0]}:${LINENO} (status ${?})" >&2' ERR

REPO_DIR="$( cd "$( dirname "$( readlink -f "${BASH_SOURCE[0]}" )" )/.." && pwd )"
cd "${REPO_DIR}"

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

#
## Variables
#

PACKAGE="kali-installer-i386ver"
DIST_DIR="${REPO_DIR}/dist"
VERSION="${1:-}"

[ -n "${VERSION}" ] \
  || VERSION="$( git describe --tags --always 2>/dev/null || date -u +%Y.%m.%d )"

## Debian versions must start with a digit and avoid spaces/slashes
DEB_VERSION="$( echo "${VERSION}" | sed -E 's/[^A-Za-z0-9.+~:-]//g; s/^[^0-9]+//' )"
[ -n "${DEB_VERSION}" ] \
  || DEB_VERSION="0.0.0"

MAINTAINER="${MAINTAINER:-$( git config user.name 2>/dev/null || echo "Kali Installer Fork" ) <$( git config user.email 2>/dev/null || echo "noreply@localhost" )>}"

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

#
## Functions
#

vecho() { echo "$ ${*}"; "${@}"; }

cleanup() {
  [ -n "${STAGE:-}" ] && rm -rf "${STAGE}"
  return 0
}
trap cleanup EXIT

build_zip() {
  local _zip="${DIST_DIR}/${PACKAGE}_${VERSION}.zip"

  vecho mkdir -p "${DIST_DIR}"
  vecho git archive \
    --format=zip \
    --prefix="${PACKAGE}/" \
    --output="${_zip}" \
    HEAD

  echo "  -> ${_zip}"
}

build_deb() {
  local _deb="${DIST_DIR}/${PACKAGE}_${DEB_VERSION}_all.deb"
  local _size=

  STAGE="$( mktemp -d )"

  vecho install -d \
    "${STAGE}/DEBIAN" \
    "${STAGE}/usr/bin" \
    "${STAGE}/usr/share/${PACKAGE}"

  vecho cp -a \
    build.sh \
    build-in-container.sh \
    Dockerfile \
    LICENSE \
    README.md \
    README.es.md \
    docs \
    kali-config \
    packaging \
    simple-cdd \
    "${STAGE}/usr/share/${PACKAGE}/"

  ## Disposable build state should never end up in the package
  rm -rf "${STAGE}/usr/share/${PACKAGE}/simple-cdd/tmp" \
         "${STAGE}/usr/share/${PACKAGE}/simple-cdd/images" \
         "${STAGE}/usr/share/${PACKAGE}/simple-cdd/debian-cd"

  vecho ln -s "/usr/share/${PACKAGE}/build.sh" "${STAGE}/usr/bin/${PACKAGE}"

  _size="$( du -sk "${STAGE}/usr" | awk '{ print $1 }' )"

  cat > "${STAGE}/DEBIAN/control" <<EOF
Package: ${PACKAGE}
Version: ${DEB_VERSION}
Section: misc
Priority: optional
Architecture: all
Depends: bash, simple-cdd, debian-cd, cpio, mtools, dosfstools, xorriso, wget, ca-certificates, reprepro
Installed-Size: ${_size}
Maintainer: ${MAINTAINER}
Description: Kali Linux installer ISO builder (i386-capable fork)
 Wrapper around simple-cdd and debian-cd which builds Kali Linux
 installer ISOs. This fork keeps i386 support and can run on Kali,
 Debian and Ubuntu hosts (see: build.sh --install-deps).
EOF

  vecho dpkg-deb --root-owner-group --build "${STAGE}" "${_deb}"

  echo "  -> ${_deb}"
}

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

#
## Main
#

echo "Building release artifacts for ${PACKAGE} ${VERSION}"
echo "  - deb version: ${DEB_VERSION}"
echo "  - output dir : ${DIST_DIR}"

build_zip
build_deb

echo "Done:"
find "${DIST_DIR}" -maxdepth 1 -type f \
  -name "${PACKAGE}_*" \
  | sort \
  | sed 's|^|  * |'
