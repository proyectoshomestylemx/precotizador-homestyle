"""Firma el APK con la llave fija de HomeStyle.

Android solo deja instalar una versión nueva encima de la anterior si las dos llevan la misma
firma. La compilación de GitHub usa una firma de pruebas distinta cada vez, así que el APK que
se reparte siempre pasa por aquí. La llave NO va en el repositorio.

Uso:  python3 herramientas/firmar_apk.py entrada.apk salida.apk carpeta_de_la_llave
La carpeta contiene homestyle.p12 y clave.txt. Requiere apksigner (apt install apksigner).
"""

import subprocess
import sys
from pathlib import Path


def main() -> None:
    entrada, salida, carpeta = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    llave, clave = carpeta / "homestyle.p12", carpeta / "clave.txt"
    for archivo in (llave, clave):
        if not archivo.exists():
            sys.exit(f"Falta {archivo}. No crees otra llave: las apps instaladas dejarían de actualizarse.")
    subprocess.run(
        ["apksigner", "sign", "--ks", str(llave), "--ks-type", "PKCS12", "--ks-pass", f"file:{clave}", "--out", salida, entrada],
        check=True,
    )
    subprocess.run(["apksigner", "verify", "--print-certs", salida], check=True)


if __name__ == "__main__":
    main()
