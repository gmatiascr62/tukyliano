#!/usr/bin/env python3
"""Saca los tiempos de cada renglón de un audio que ya existe.

Hermano de `generar_audio_novela.py`, pero no genera nada: le da a
ElevenLabs el MP3 y el texto y pide la alineación forzada, que devuelve
el principio y el final de cada carácter. No cuesta lo que cuesta
generar voz.

Para qué sirve, además de lo obvio:

  - Recuperar los tiempos de un audio que ya se pagó. Pasó con los diez
    capítulos de Ferrante: el generador reescribía `tiempos.json` en cada
    corrida y se llamó diez veces, así que quedaron los del último. Los
    MP3 estaban; las marcas no. Esto los recuperó sin volver a pagar.
  - Marcar un audio que no salió de ElevenLabs: una grabación de verdad,
    por ejemplo.

Se midió contra la verdad antes de confiar en él. El capítulo 10 de
Ferrante conservaba los tiempos que había devuelto la generación, y la
alineación coincide con ellos: 0,2 s de diferencia promedio y 0,63 s en
el peor renglón, sobre renglones de unos tres segundos.

Necesita el permiso `forced_alignment` en la clave. Sin él contesta 401 y
lo dice con todas las letras.

Uso:
    python3 scripts/alinear_audio_novela.py <serie> [--solo 1]
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RACCONTI = RAIZ / "flutter_app" / "assets" / "racconti.json"


def alinear(mp3: Path, texto: str) -> list[dict]:
    orden = ["curl", "-s", "--max-time", "600", "-X", "POST",
             "https://api.elevenlabs.io/v1/forced-alignment",
             "-F", f"file=@{mp3}", "-F", "text=<-"]
    clave = os.environ.get("ELEVENLABS_API_KEY")
    if clave:
        orden += ["-H", f"xi-api-key: {clave}"]
    hecho = subprocess.run(orden, input=texto.encode(),
                           capture_output=True, check=True)
    datos = json.loads(hecho.stdout)
    if "characters" not in datos:
        sys.exit(f"{mp3.name}: {json.dumps(datos)[:300]}")
    return datos["characters"]


def duracion(mp3: Path) -> float | None:
    if not shutil.which("ffprobe"):
        return None
    hecho = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", str(mp3)], capture_output=True, text=True)
    return float(hecho.stdout.strip()) if hecho.returncode == 0 else None


def main() -> None:
    corta = argparse.ArgumentParser()
    corta.add_argument("serie")
    corta.add_argument("--solo", type=int)
    args = corta.parse_args()

    datos = json.loads(RACCONTI.read_text(encoding="utf-8"))
    capitulos = [c for c in datos["racconti"] if c.get("serie") == args.serie]
    if not capitulos:
        sys.exit(f"No hay ninguna serie {args.serie!r} en racconti.json")
    if args.solo:
        capitulos = [capitulos[args.solo - 1]]

    carpeta = RAIZ / "audio-novelas" / args.serie
    archivo = carpeta / "tiempos.json"
    tiempos = (json.loads(archivo.read_text(encoding="utf-8"))
               if archivo.exists() else {})

    for capitulo in capitulos:
        mp3 = carpeta / f"{capitulo['id']}.mp3"
        if not mp3.exists():
            sys.exit(f"Falta {mp3}")
        frases = [linea["it"] for linea in capitulo["lineas"]]
        texto = " ".join(frases)

        letras = alinear(mp3, texto)
        if len(letras) != len(texto):
            sys.exit(f"{capitulo['id']}: alineó {len(letras)} caracteres y el "
                     f"texto tiene {len(texto)}")

        renglones, pos = [], 0
        for frase in frases:
            i = texto.index(frase, pos)
            pos = i + len(frase)
            renglones.append({
                "texto": frase,
                "desde": round(letras[i]["start"], 2),
                "hasta": round(letras[i + len(frase) - 1]["end"], 2),
            })

        if any(r["desde"] > r["hasta"] for r in renglones):
            sys.exit(f"{capitulo['id']}: un renglón termina antes de empezar")
        if any(renglones[i]["hasta"] > renglones[i + 1]["desde"] + 0.01
               for i in range(len(renglones) - 1)):
            sys.exit(f"{capitulo['id']}: hay renglones que se pisan")
        dura = duracion(mp3)
        if dura is not None and renglones[-1]["hasta"] > dura + 0.5:
            sys.exit(f"{capitulo['id']}: el último renglón termina en "
                     f"{renglones[-1]['hasta']}s y el audio dura {dura:.2f}s")

        tiempos[capitulo["id"]] = {
            "archivo": mp3.name,
            "segundos": round(dura) if dura else 0,
            "bytes": mp3.stat().st_size,
            "renglones": renglones,
        }
        print(f"  {capitulo['id']}: {len(renglones)} renglones, "
              f"{int(dura)//60}:{int(dura)%60:02d} ✓")

    archivo.write_text(json.dumps(tiempos, ensure_ascii=False, indent=1) + "\n",
                       encoding="utf-8")
    print(f"\n{archivo}: {len(tiempos)} capítulos")


if __name__ == "__main__":
    main()
