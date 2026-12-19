#!/data/data/com.termux/files/usr/bin/bash
# Versión Termux de kali-installer-i-386-ver. No requiere root.
set -euo pipefail
echo "kali-installer-i-386-ver — versión Termux"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -f "$ROOT/README.md" ]; then head -20 "$ROOT/README.md"; fi
if [ $# -gt 0 ]; then
  echo "Ejecutando: $*"
  "$@"
else
  echo "Uso: ./kali-installer-i-386-ver.sh <comando> [args...]"
  echo "Ejemplo: ./kali-installer-i-386-ver.sh bash $ROOT/scripts/build.sh"
fi
