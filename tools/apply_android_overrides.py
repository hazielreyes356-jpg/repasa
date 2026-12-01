#!/usr/bin/env python3
"""Ajusta el proyecto Android que genera `flutter create` (Entrega 8).

- Permiso de INTERNET en la versión de publicación (sin él no sincroniza).
- Nombre visible «Repasa».
- Enlace io.repasa.app://login-callback para la recuperación de contraseña.

Se puede ejecutar varias veces: no duplica nada.
Uso: python3 tools/apply_android_overrides.py app/android
"""
import os
import re
import sys

INTERNET = '<uses-permission android:name="android.permission.INTERNET"/>'
DEEP_LINK = '''            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="io.repasa.app" android:host="login-callback" />
            </intent-filter>
'''


def main():
    if len(sys.argv) != 2:
        sys.exit('Uso: apply_android_overrides.py <carpeta android>')
    ruta = os.path.join(sys.argv[1], 'app', 'src', 'main', 'AndroidManifest.xml')
    with open(ruta, encoding='utf-8') as f:
        xml = f.read()
    original = xml

    if 'android.permission.INTERNET' not in xml:
        xml = re.sub(r'(<manifest[^>]*>)', r'\1\n    ' + INTERNET, xml, count=1)
    xml = re.sub(r'android:label="[^"]*"', 'android:label="Repasa"', xml, count=1)
    if 'io.repasa.app' not in xml:
        i = xml.find('</activity>')
        if i < 0:
            sys.exit('No se encontró la actividad principal en AndroidManifest.xml')
        i = xml.rfind('\n', 0, i) + 1  # inicio de la línea de </activity>
        xml = xml[:i] + DEEP_LINK + xml[i:]

    for necesario in ('android.permission.INTERNET', 'android:label="Repasa"', 'io.repasa.app'):
        if necesario not in xml:
            sys.exit(f'No se pudo aplicar «{necesario}» en {ruta}')
    if xml != original:
        with open(ruta, 'w', encoding='utf-8') as f:
            f.write(xml)
        print(f'Ajustado: {ruta}')
    else:
        print(f'Sin cambios: {ruta}')


if __name__ == '__main__':
    main()
