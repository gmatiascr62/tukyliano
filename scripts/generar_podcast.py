#!/usr/bin/env python3
"""Genera el audio de un episodio del podcast con ElevenLabs.

Por qué así y no de otra forma, que es lo que se pierde si no queda escrito:

  - Un solo pedido con el texto entero. Generar frase por frase y pegarlas
    daba los tiempos gratis, pero el audio salía plano: el modelo no sabe
    qué venía antes de cada frase. De corrido suena encadenado.

  - Los tiempos NO se deducen del audio. ElevenLabs devuelve a qué segundo
    corresponde cada carácter del texto, y el arranque de una frase es el
    tiempo de su primer carácter. Deducirlos se probó de tres formas y las
    tres fallaron: Gemini por tramos pega todo al cero, Gemini del audio
    entero los estira un 17%, y detectar silencios da 241 pausas para 141
    frases porque también se respira en el medio.

  - Se pide en streaming. La respuesta entera hace que ElevenLabs corte con
    502 en un texto de este largo.

  - El texto devuelto se compara carácter por carácter con el enviado. Si no
    coincide, los índices no significan nada y el proceso corta acá en vez de
    publicar tiempos inventados.

La clave de la API no está en ningún archivo: en el entorno de nube la
inyecta el proxy. Fuera de ahí, exportá ELEVENLABS_API_KEY.

Uso:
    python3 scripts/generar_podcast.py <archivo.mp3> [--estabilidad 0.3] [--seco]

    <archivo.mp3>  el valor de "audio" del episodio en podcast.json
    --seco         no escribe nada; genera, verifica e informa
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
PODCAST = RAIZ / "flutter_app" / "assets" / "podcast.json"
AUDIOS = RAIZ / "flutter_app" / "assets" / "audio"

VOZ = "0LVgsGv7iIw8nIYdxLEw"
MODELO = "eleven_turbo_v2_5"
IDIOMA = "it"
FORMATO = "mp3_44100_128"


def pedir(texto: str, estabilidad: float, destino: Path) -> tuple[bytes, list[str], list[float]]:
    """Pide el audio y devuelve (mp3, caracteres, segundos de cada carácter)."""
    cuerpo = {
        "text": texto,
        "model_id": MODELO,
        "language_code": IDIOMA,
        "voice_settings": {"stability": estabilidad},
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
    codigo = hecho.stdout.decode().strip()
    if codigo != "200":
        sys.exit(f"ElevenLabs contestó {codigo}: {destino.read_text()[:400]}")

    audio, caracteres, segundos = b"", [], []
    for renglon in destino.read_text().splitlines():
        if not renglon.strip():
            continue
        trozo = json.loads(renglon)
        if trozo.get("audio_base64"):
            audio += base64.b64decode(trozo["audio_base64"])
        alineado = trozo.get("alignment")
        if alineado:
            caracteres += alineado["characters"]
            segundos += alineado["character_start_times_seconds"]
    return audio, caracteres, segundos


def duracion(mp3: Path) -> float | None:
    if not shutil.which("ffprobe"):
        return None
    hecho = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", str(mp3)],
        capture_output=True, text=True)
    return float(hecho.stdout.strip()) if hecho.returncode == 0 else None


def main() -> None:
    corta = argparse.ArgumentParser()
    corta.add_argument("audio")
    corta.add_argument("--estabilidad", type=float, default=0.3)
    corta.add_argument("--seco", action="store_true")
    args = corta.parse_args()

    datos = json.loads(PODCAST.read_text(encoding="utf-8"))
    episodios = [e for e in datos["episodios"] if e.get("audio") == args.audio]
    if len(episodios) != 1:
        sys.exit(f"En podcast.json no hay exactamente un episodio con audio {args.audio!r}")
    episodio = episodios[0]
    frases = [linea["it"] for linea in episodio["lineas"]]

    # Un espacio entre frases: el texto va de corrido, como se lee.
    texto = " ".join(frases)
    arranques, cursor = [], 0
    for frase in frases:
        arranques.append(cursor)
        cursor += len(frase) + 1

    print(f"{episodio['titulo']}: {len(frases)} frases, {len(texto)} caracteres, "
          f"estabilidad {args.estabilidad}")

    with tempfile.TemporaryDirectory() as tmp:
        cruda = Path(tmp) / "respuesta.ndjson"
        audio, caracteres, segundos = pedir(texto, args.estabilidad, cruda)

    # La verificación que hace que los tiempos signifiquen algo.
    devuelto = "".join(caracteres)
    if devuelto != texto:
        for i, (a, b) in enumerate(zip(devuelto, texto)):
            if a != b:
                sys.exit(f"El texto devuelto no coincide en el carácter {i}: "
                         f"{a!r} en vez de {b!r}\n  ...{texto[max(0,i-60):i+60]!r}")
        sys.exit(f"El texto devuelto mide {len(devuelto)} y el enviado {len(texto)}")
    if len(segundos) != len(texto):
        sys.exit(f"Vinieron {len(segundos)} tiempos para {len(texto)} caracteres")

    tiempos = [round(segundos[i], 2) for i in arranques]
    if any(tiempos[i] > tiempos[i + 1] for i in range(len(tiempos) - 1)):
        sys.exit("Los tiempos no crecen")

    destino = AUDIOS / args.audio
    if args.seco:
        destino = Path(tempfile.gettempdir()) / args.audio
    destino.write_bytes(audio)

    dura = duracion(destino)
    if dura is not None:
        if tiempos[-1] >= dura:
            sys.exit(f"La última frase arranca en {tiempos[-1]}s y el audio dura {dura:.2f}s")
        print(f"  audio: {len(audio):,} bytes, {int(dura)//60}:{int(dura)%60:02d}")
    print(f"  texto devuelto idéntico al enviado ({len(texto)} caracteres)")
    print(f"  tiempos: crecen, del {tiempos[0]} al {tiempos[-1]}")

    if args.seco:
        print(f"\nSeco: audio en {destino}, podcast.json sin tocar.")
        return

    for linea, cuando in zip(episodio["lineas"], tiempos):
        linea["t"] = cuando
    PODCAST.write_text(
        json.dumps(datos, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"\nEscritos {destino} y {PODCAST.name}.")


if __name__ == "__main__":
    main()
