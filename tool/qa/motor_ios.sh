#!/usr/bin/env bash
# motor_ios.sh <Runner.app>: falla si a la app le falta alguna función del motor de lectura,
# que es lo que deja la pantalla en blanco al abrir. Solo en macOS con Xcode.
set -euo pipefail
app=$1
visibles=$(for b in "$app/Runner" "$app"/*.dylib; do if [ -f "$b" ]; then xcrun dyld_info -exports "$b"; fi; done)
faltan=0
for f in $(grep -oE '_frb_[a-z0-9_]+' ios/Flutter/Motor.xcconfig | sort -u); do
  grep -qE "[[:space:]]$f\$" <<<"$visibles" || { echo "::error::Falta $f en $app"; faltan=1; }
done
[ "$faltan" = 0 ] && echo "El motor de lectura está dentro de $app"
exit "$faltan"
