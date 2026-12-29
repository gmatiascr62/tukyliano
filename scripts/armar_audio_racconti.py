"""Junta los audios de los racconti en un catálogo, con sus tiempos.

grabar_racconti.py deja un mp3 y un json por cuento; esto los junta en
`assets/racconti_audio.json`, que es lo que lee la app. Los mp3 van en
`assets/audio/racconti/`, al lado de los del podcast.

Va en un archivo aparte y no adentro de racconti.json por una razón
concreta: racconti.json se baja solo desde GitHub para corregir un texto
sin publicar un APK, y los audios viajan adentro del APK. Si los tiempos
vivieran en el archivo que se actualiza, una corrección de texto podría
dejar tiempos que no corresponden a los mp3 instalados, y eso no da
error: se oye una frase mientras está marcada otra.

Antes de escribir compara renglón por renglón contra racconti.json. Si
una frase cambió desde que se grabó, el audio ya no dice lo que dice el
texto y los tiempos están corridos de ahí en adelante; mejor negarse que
publicar eso.

    python3 scripts/armar_audio_racconti.py CARPETA
"""
import json
import pathlib
import subprocess
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ASSETS = RAIZ / 'flutter_app' / 'assets'
SALIDA = ASSETS / 'racconti_audio.json'
AUDIOS = ASSETS / 'audio' / 'racconti'


def cuantoDura(mp3):
    """Los segundos del mp3, preguntándoselos al archivo."""
    hecho = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
         '-of', 'csv=p=0', str(mp3)],
        capture_output=True, text=True, check=True)
    return round(float(hecho.stdout.strip()), 2)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    carpeta = pathlib.Path(sys.argv[1])

    racconti = {
        r['id']: r
        for r in json.loads((ASSETS / 'racconti.json').read_text())['racconti']
    }

    catalogo = {}
    for marcas in sorted(carpeta.glob('*.json')):
        datos = json.loads(marcas.read_text())
        cual = datos['id']
        cuento = racconti[cual]
        grabados = datos['renglones']
        leidos = cuento['lineas']

        if len(grabados) != len(leidos):
            raise SystemExit(
                f'{cual}: se grabaron {len(grabados)} renglones y el cuento '
                f'tiene {len(leidos)}')
        for i, (grabado, leido) in enumerate(zip(grabados, leidos)):
            if grabado['t'] != leido['it']:
                raise SystemExit(
                    f'{cual}, renglón {i + 1}: el audio dice\n'
                    f'  «{grabado["t"]}»\n'
                    f'y el cuento dice\n'
                    f'  «{leido["it"]}»\n'
                    'Hay que volver a grabarlo.')

        mp3 = AUDIOS / f'{cual}.mp3'
        if not mp3.exists():
            raise SystemExit(f'{cual}: falta {mp3}')

        catalogo[cual] = {
            'voz': datos['voz'],
            'segundos': cuantoDura(mp3),
            'bytes': mp3.stat().st_size,
            'renglones': [
                {'desde': r['desde'], 'hasta': r['hasta']} for r in grabados
            ],
        }
        print(f'{cual}: {len(grabados)} renglones, '
              f'{catalogo[cual]["segundos"]} s')

    SALIDA.write_text(json.dumps(
        {'version': 1, 'cuentos': catalogo}, ensure_ascii=False, indent=2,
    ) + '\n')
    faltan = [c for c in racconti if c not in catalogo
              and not racconti[c].get('serie')]
    print(f'\n{SALIDA.name}: {len(catalogo)} cuentos con voz grabada')
    if faltan:
        print(f'sin grabar: {", ".join(faltan)}')


if __name__ == '__main__':
    main()
