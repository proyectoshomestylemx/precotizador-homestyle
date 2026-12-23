"""Prepara build/web para abrir sin internet: escribe en sw.js la lista de archivos y su versión.

Uso, después de compilar:  python herramientas/preparar_web.py build/web
"""
import hashlib
import json
import pathlib
import sys

raiz = pathlib.Path(sys.argv[1])
sw = raiz / "sw.js"
# Variantes del motor gráfico que esta compilación no usa, y archivos de depuración.
omitir = ("canvaskit/skwasm", "canvaskit/experimental", "canvaskit/wimp")
archivos = sorted(
    p.relative_to(raiz).as_posix()
    for p in raiz.rglob("*")
    if p.is_file() and p.name not in ("sw.js", ".last_build_id") and p.suffix != ".symbols"
)
archivos = [a for a in archivos if not a.startswith(omitir)]
huella = hashlib.sha256()
for a in archivos:
    huella.update(a.encode())
    huella.update((raiz / a).read_bytes())
texto = sw.read_text(encoding="utf-8")
if "__VERSION__" not in texto:
    sys.exit("sw.js ya estaba preparado; vuelve a compilar primero.")
texto = texto.replace("__VERSION__", huella.hexdigest()[:12]).replace("/*__ARCHIVOS__*/", ", ".join(map(json.dumps, archivos)))
sw.write_text(texto, encoding="utf-8")
print(f"{len(archivos)} archivos, {sum((raiz / a).stat().st_size for a in archivos) / 1e6:.1f} MB")
