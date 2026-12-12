#!/usr/bin/env python3
"""Arma el catálogo de Escuchar de una novela, desde `racconti.json`.

La novela se lee en Racconti y se escucha en Escuchar, y son dos
pantallas con dos formatos de datos distintos. La tentación es escribir
el texto dos veces. No se hace: `racconti.json` es el único lugar donde
vive el texto, y este script arma el otro archivo a partir de él.

El test `catalogo_novela_test.dart` comprueba que los dos sigan diciendo
lo mismo. Si alguien corrige una frase en `racconti.json` y se olvida de
volver a correr esto, el test lo grita. Esa es la mitad importante: sin
el test, los dos archivos se separan en silencio y nadie se entera hasta
que el renglón iluminado no coincide con lo que suena.

Los tiempos salen de `audio-novelas/<serie>/tiempos.json`, que escriben
`generar_audio_novela.py` o `alinear_audio_novela.py`.

Uso:
    python3 scripts/armar_catalogo_novela.py <serie> <salida.json> \
        --base <url de donde se bajan los mp3> --titulo "..." --autor "..."

Para los Ferrante ese --base es
https://raw.githubusercontent.com/gmatiascr62/tukyliano/audios-ferrante
—una rama que no tiene código, sólo los diez mp3, igual que
`audios-tuky`— así el audio no pesa en el APK.
"""

import argparse
import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RACCONTI = RAIZ / "flutter_app" / "assets" / "racconti.json"


def main() -> None:
    corta = argparse.ArgumentParser()
    corta.add_argument("serie")
    corta.add_argument("salida")
    corta.add_argument("--base", required=True)
    corta.add_argument("--titulo", required=True)
    corta.add_argument("--autor", required=True)
    args = corta.parse_args()

    datos = json.loads(RACCONTI.read_text(encoding="utf-8"))
    capitulos = [c for c in datos["racconti"] if c.get("serie") == args.serie]
    if not capitulos:
        sys.exit(f"No hay ninguna serie {args.serie!r} en racconti.json")

    marcas = json.loads(
        (RAIZ / "audio-novelas" / args.serie / "tiempos.json")
        .read_text(encoding="utf-8"))

    fuera = []
    for capitulo in capitulos:
        tiempo = marcas.get(capitulo["id"])
        if tiempo is None:
            sys.exit(f"Faltan los tiempos de {capitulo['id']}")
        frases = [linea["it"] for linea in capitulo["lineas"]]
        suyos = [r["texto"] for r in tiempo["renglones"]]
        if frases != suyos:
            sys.exit(f"{capitulo['id']}: los tiempos no son de este texto. "
                     f"Volvé a correr el alineador.")
        fuera.append({
            "id": capitulo["id"],
            # Sin el "Capitolo N ·" delante: en Escuchar ya se sabe que
            # son capítulos, y el prefijo repetido come el ancho que
            # necesita el título de verdad.
            "titulo": capitulo["titulo"].split("·", 1)[-1].strip(),
            "archivo": tiempo["archivo"],
            "segundos": tiempo["segundos"],
            "bytes": tiempo["bytes"],
            "renglones": [
                {"t": r["texto"], "desde": r["desde"], "hasta": r["hasta"]}
                for r in tiempo["renglones"]
            ],
        })

    catalogo = {
        "version": 1,
        "base": args.base,
        "titulo": args.titulo,
        "autor": args.autor,
        "credito": "Texto y voz propios de DueParole.",
        "capitulos": fuera,
    }
    destino = Path(args.salida)
    destino.write_text(
        json.dumps(catalogo, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8")
    print(f"{destino}: {len(fuera)} capítulos, "
          f"{sum(len(c['renglones']) for c in fuera)} renglones, "
          f"{sum(c['segundos'] for c in fuera)} segundos")


if __name__ == "__main__":
    main()
