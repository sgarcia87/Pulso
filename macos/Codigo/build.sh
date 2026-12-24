#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
output="${1:-$PWD/dist}"
cache="${SWIFT_MODULECACHE_PATH:-${TMPDIR:-/tmp}/PulsoModules}"
mkdir -p "$output"
if [ -e "$output/Pulso.app" ]; then
    echo "Ya existe Pulso.app en el destino. Elige otra carpeta con ./build.sh /ruta/nueva."
    exit 1
fi
app="$tmp/Pulso.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
swiftc -module-cache-path "$cache" Icon.swift -o "$tmp/icon"
"$tmp/icon" "$app/Contents/Resources/Pulso.icns"
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path "$cache" -O -whole-module-optimization -parse-as-library Sources/*.swift -o "$app/Contents/MacOS/Pulso"
/usr/bin/codesign --force --sign - --entitlements Pulso.entitlements "$app"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
mv "$app" "$output/"
echo "Aplicación compilada en $output/Pulso.app"
