#!/usr/bin/env python3
"""Los íconos de la app para elegir, a partir de `tool/colores_de_iconos.json`.

    python3 tool/generar_iconos.py

Escribe, y no se editan a mano: el color y el ícono adaptativo de cada uno, el PNG redondo
para Android 7, la figura del logotipo (la del selector y la del ícono adaptativo) y los
`activity-alias` del manifiesto. Requiere `rsvg-convert`.
"""
import json
import os
import re
import subprocess

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(RAIZ, 'android/app/src/main/res')
MANIFIESTO = os.path.join(RAIZ, 'android/app/src/main/AndroidManifest.xml')
# Cuánto del lienzo del ícono adaptativo ocuparía el disco de la marca.
DISCO = 0.627
CABECERA = '<?xml version="1.0" encoding="utf-8"?>\n<!-- Generado por tool/generar_iconos.py. -->\n'


def escribir(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8') as f:
        f.write(texto)


def png(svg, lado, ruta):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    subprocess.run(['rsvg-convert', '-w', str(lado), '-h', str(lado), '-o', ruta],
                   input=svg.encode(), check=True)


def alias(nombre, icono, encendido):
    return f'''        <activity-alias
            android:name="{nombre}"
            android:enabled="{str(encendido).lower()}"
            android:exported="true"
            android:icon="{icono}"
            android:targetActivity=".PrincipalActivity">
            <meta-data
                android:name="io.flutter.embedding.android.NormalTheme"
                android:resource="@style/NormalTheme" />
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity-alias>
'''


def main():
    with open(os.path.join(RAIZ, 'assets/images/logo.svg'), encoding='utf-8') as f:
        svg = f.read()
    with open(os.path.join(RAIZ, 'tool/colores_de_iconos.json'), encoding='utf-8') as f:
        colores = dict(sorted(json.load(f).items()))
    disco = re.search(r'<circle\b[^>]*/>', svg).group(0)
    png(svg.replace(disco, ''), 256, os.path.join(RAIZ, 'assets/images/logo_figura.png'))
    # La figura del ícono adaptativo va SIN el disco: con él, sobre otro color se ve un
    # ícono dentro de otro, y el monocromo de Android sale como una mancha redonda.
    lado = float(re.search(r'viewBox="0 0 (\d+)', svg).group(1))
    radio = float(re.search(r'\br="([\d.]+)"', disco).group(1))
    k = DISCO * lado / (2 * radio)
    dentro = re.search(r'<svg[^>]*>(.*)</svg>', svg.replace(disco, ''), re.S).group(1)
    figura = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {lado} {lado}">'
              f'<g transform="translate({lado * (1 - k) / 2} {lado * (1 - k) / 2}) scale({k})">{dentro}</g></svg>')
    for densidad, x in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
        png(figura, round(108 * x), os.path.join(RES, f'mipmap-{densidad}/ic_launcher_foreground.png'))
    escribir(os.path.join(RES, 'values/iconos_app.xml'), CABECERA + '<resources>\n' + ''.join(
        f'    <color name="icono_{k}">{v}</color>\n' for k, v in colores.items()) + '</resources>\n')
    for k, v in colores.items():
        escribir(os.path.join(RES, f'mipmap-anydpi-v26/icono_{k}.xml'), CABECERA + f'''<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icono_{k}" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''')
        png(svg.replace(disco, re.sub(r'fill="[^"]+"', f'fill="{v}"', disco)), 144,
            os.path.join(RES, f'mipmap-xxhdpi/icono_{k}.png'))
    with open(MANIFIESTO, encoding='utf-8') as f:
        xml = f.read()
    # El de fábrica conserva el nombre de la actividad de la 1.0 (ver IconoDeLaApp.kt).
    bloque = alias('.MainActivity', '@mipmap/ic_launcher', True) + ''.join(
        alias(f'.Icono_{k}', f'@mipmap/icono_{k}', False) for k in colores)
    nuevo, n = re.subn(r'(<!-- iconos: inicio -->\n).*?([ \t]*<!-- iconos: fin -->)',
                       lambda m: m.group(1) + bloque + m.group(2), xml, flags=re.S)
    assert n == 1, 'faltan las marcas de los iconos en el manifiesto'
    escribir(MANIFIESTO, nuevo)
    print(f'{len(colores)} íconos, además del de fábrica.')


if __name__ == '__main__':
    main()
