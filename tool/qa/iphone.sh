#!/usr/bin/env bash
# iphone.sh <Runner.app> <salida>: instala la app en un iPhone simulado, la abre en los tres
# idiomas y en oscuro, y falla si se cierra sola o deja un error sin capturar. Solo en macOS con Xcode.
set -euo pipefail
app=$1; salida=$2; mkdir -p "$salida"
id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")
tel=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
d = json.load(sys.stdin)["devices"]
t = [(k, x["name"], x["udid"]) for k, v in d.items() if "iOS" in k for x in v if x["name"].startswith("iPhone")]
print(sorted(t, key=lambda x: (x[0], "Pro" not in x[1], x[1]))[-1][2])')
xcrun simctl list devices | grep "$tel" | tee "$salida/modelo.txt"
xcrun simctl boot "$tel"
xcrun simctl bootstatus "$tel" -b
xcrun simctl status_bar "$tel" override --time 9:41 --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$tel" "$app"

abrir() { # <nombre> <espera> <argumentos…>
  local nombre=$1 espera=$2; shift 2
  xcrun simctl terminate "$tel" "$id" 2>/dev/null || true
  local pid
  pid=$(xcrun simctl launch "$tel" "$id" "$@" | awk '{print $NF}')
  sleep "$espera"
  xcrun simctl io "$tel" screenshot "$salida/$nombre.png"
  if ! kill -0 "$pid" 2>/dev/null; then
    echo "::error::La app se cerro sola en $nombre"
    cp ~/Library/Logs/DiagnosticReports/Runner* "$salida/" 2>/dev/null || true
    exit 1
  fi
  echo "$nombre: abierta tras $espera s"
}

abrir es 40 -AppleLanguages "(es)" -AppleLocale es_CO
abrir en 15 -AppleLanguages "(en)" -AppleLocale en_US
abrir pt 15 -AppleLanguages "(pt)" -AppleLocale pt_BR
xcrun simctl ui "$tel" appearance dark
abrir oscuro 15 -AppleLanguages "(es)" -AppleLocale es_CO
# Salir y volver, como al cambiar de app.
xcrun simctl launch "$tel" com.apple.Preferences >/dev/null
sleep 5
xcrun simctl launch "$tel" "$id" >/dev/null
sleep 8
xcrun simctl io "$tel" screenshot "$salida/al-volver.png"
xcrun simctl spawn "$tel" log show --last 4m --style compact --predicate 'process == "Runner"' 2>/dev/null \
  | grep -i "exception\|error\|fatal" | head -200 > "$salida/errores.txt" || true
if grep -q "Unhandled Exception" "$salida/errores.txt"; then
  echo "::error::La app dejo un error sin capturar"
  grep "Unhandled Exception" "$salida/errores.txt" | cut -c1-300 | head -3
  exit 1
fi
