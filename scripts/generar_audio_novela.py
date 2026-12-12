#!/usr/bin/env python3
"""Genera el audio de una novela de `racconti.json` con ElevenLabs.

Hermano de `generar_podcast.py`, y aparte de él por dos razones: lee otro
archivo, y necesita el principio **y el final** de cada renglón, no sólo
el arranque. La pantalla de lecturas —la de Pinocchio y las fábulas—
ilumina el renglón mientras suena y para eso le hacen falta los dos.

Vale lo mismo que para el podcast, y por eso no se repite acá: los
tiempos no se deducen del audio, los devuelve ElevenLabs carácter por
carácter; el texto devuelto se compara con el enviado y si no coincide el
proceso corta; y se pide en streaming porque la respuesta entera corta
con 502. El porqué de cada una está en el README.

La voz es la de las novelas, distinta de la del podcast a propósito.

La clave no está en ningún archivo: en la nube la inyecta el proxy. Fuera
de ahí, exportá ELEVENLABS_API_KEY.

Uso:
    python3 scripts/generar_audio_novela.py <serie> [--solo 1] [--seco]
"""

import argparse
import base64
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RACCONTI = RAIZ / "flutter_app" / "assets" / "racconti.json"

VOZ = "7itfebRFmfmZSBSR31JR"   # la de las novelas; la del podcast es otra
MODELO = "eleven_turbo_v2_5"
IDIOMA = "it"
FORMATO = "mp3_44100_128"
ESTABILIDAD = 0.3


def pedir(texto: str, destino: Path):
    """Devuelve (mp3, caracteres, arranques, finales)."""
    cuerpo = {
        "text": texto,
        "model_id": MODELO,
        "language_code": IDIOMA,
        "voice_settings": {"stability": ESTABILIDAD},
    }
    url = (
        f"https://api.elevenlabs.io/v1/text-to-speech/{VOZ}"
        f"/stream/with-timestamps?output_format={FORMATO}"
    )
    orden = ["curl", "-s", "--max-time", "900", "-X", "POST", url,
             "-H", "Content-Type: application/json"]
    clave = os.environ.get("ELEVENLABS_API_KEY")
    if clave:
        orden += ["-H", f"xi-api-key: {clave}"]
    orden += ["--data-binary", "@-", "-o", str(destino), "-w", "%{http_code}"]

    hecho = subprocess.run(orden, input=json.dumps(cuerpo).encode(),
                           capture_output=True, check=True)
    if hecho.stdout.decode().strip() != "200":
        sys.exit(f"ElevenLabs contestó {hecho.stdout.decode()}: "
                 f"{destino.read_text()[:400]}")

    audio, letras, desde, hasta = b"", [], [], []
    for renglon in destino.read_text().splitlines():
        if not renglon.strip():
            continue
        trozo = json.loads(renglon)
        if trozo.get("audio_base64"):
            audio += base64.b64decode(trozo["audio_base64"])
        alineado = trozo.get("alignment")
        if alineado:
            letras += alineado["characters"]
            desde += alineado["character_start_times_seconds"]
            hasta += alineado.get(
                "character_end_times_seconds",
                alineado["character_start_times_seconds"],
            )
    return audio, letras, desde, hasta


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
    corta.add_argument("--solo", type=int, help="un capítulo, por número")
    corta.add_argument("--seco", action="store_true")
    args = corta.parse_args()

    datos = json.loads(RACCONTI.read_text(encoding="utf-8"))
    capitulos = [c for c in datos["racconti"] if c.get("serie") == args.serie]
    if not capitulos:
        sys.exit(f"No hay ninguna serie {args.serie!r} en racconti.json")
    if args.solo:
        capitulos = [capitulos[args.solo - 1]]

    salida = RAIZ / "audio-novelas" / args.serie
    if not args.seco:
        salida.mkdir(parents=True, exist_ok=True)

    # Se parte de lo que ya hay, y no de cero.
    #
    # Antes esto empezaba vacío y se escribía entero al final. Con --solo
    # eso borraba los tiempos de todos los demás capítulos, y los tiempos
    # no se pueden recalcular sin volver a pagar el audio. Pasó: se
    # generaron los diez de Ferrante llamando al script diez veces y
    # quedaron los del último.
    archivo = salida / "tiempos.json"
    tiempos = (
        json.loads(archivo.read_text(encoding="utf-8"))
        if archivo.exists() and not args.seco
        else {}
    )

    for capitulo in capitulos:
        frases = [linea["it"] for linea in capitulo["lineas"]]
        texto = " ".join(frases)
        arranques, cursor = [], 0
        for frase in frases:
            arranques.append(cursor)
            cursor += len(frase) + 1
        finales = [a + len(f) - 1 for a, f in zip(arranques, frases)]

        with tempfile.TemporaryDirectory() as tmp:
            audio, letras, desde, hasta = pedir(
                texto, Path(tmp) / "respuesta.ndjson")

        devuelto = "".join(letras)
        if devuelto != texto:
            for i, (a, b) in enumerate(zip(devuelto, texto)):
                if a != b:
                    sys.exit(f"{capitulo['id']}: el texto devuelto no coincide "
                             f"en el carácter {i}: {a!r} en vez de {b!r}")
            sys.exit(f"{capitulo['id']}: devolvió {len(devuelto)} caracteres "
                     f"y se enviaron {len(texto)}")
        if len(desde) != len(texto):
            sys.exit(f"{capitulo['id']}: {len(desde)} tiempos para "
                     f"{len(texto)} caracteres")

        renglones = [
            {"texto": f,
             "desde": round(desde[a], 2),
             "hasta": round(hasta[h], 2)}
            for f, a, h in zip(frases, arranques, finales)
        ]
        if any(r["desde"] > r["hasta"] for r in renglones):
            sys.exit(f"{capitulo['id']}: hay un renglón que termina antes de "
                     f"empezar")
        if any(renglones[i]["hasta"] > renglones[i + 1]["desde"] + 0.01
               for i in range(len(renglones) - 1)):
            sys.exit(f"{capitulo['id']}: hay renglones que se pisan")

        destino = (Path(tempfile.gettempdir()) if args.seco else salida)
        destino = destino / f"{capitulo['id']}.mp3"
        destino.write_bytes(audio)
        dura = duracion(destino)
        if dura is not None and renglones[-1]["hasta"] > dura + 0.5:
            sys.exit(f"{capitulo['id']}: el último renglón termina en "
                     f"{renglones[-1]['hasta']}s y el audio dura {dura:.2f}s")

        tiempos[capitulo["id"]] = {
            "archivo": f"{capitulo['id']}.mp3",
            "segundos": round(dura) if dura else 0,
            "bytes": len(audio),
            "renglones": renglones,
        }
        print(f"  {capitulo['id']}: {len(texto):,} caracteres, "
              f"{int(dura)//60}:{int(dura)%60:02d}, {len(audio):,} bytes, "
              f"{len(renglones)} renglones ✓")

    if args.seco:
        print("\nSeco: nada escrito.")
        return
    (salida / "tiempos.json").write_text(
        json.dumps(tiempos, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8")
    print(f"\nEn {salida}: {len(tiempos)} audios y tiempos.json")


if __name__ == "__main__":
    main()
