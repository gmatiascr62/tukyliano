"""Graba los 14 racconti sueltos con ElevenLabs, con los tiempos adentro.

Son los únicos textos de la app sin voz grabada: los lee el motor del
celular, renglón por renglón.

Usa el endpoint `with-timestamps`, que devuelve el audio y además en qué
segundo empieza y termina **cada carácter**. De ahí salen los tiempos de
cada frase sin alinear nada: no hay que correr un alineador contra el
audio ni revisar a mano si se corrió un renglón. Es la diferencia entre
un dato medido y uno adivinado, y acá importa porque tocar un renglón
tiene que reproducir ese renglón.

La clave no está en ningún lado del repositorio ni de este archivo: la
pone el proxy de la sesión en los pedidos a api.elevenlabs.io.

    python3 scripts/grabar_racconti.py VOZ CARPETA [cuento ...]

VOZ es el id de la voz de ElevenLabs. CARPETA es dónde dejar los mp3 y
los json de tiempos. Sin cuentos, hace los catorce; con nombres, sólo
ésos, que es lo que sirve para reintentar uno que salió mal.
"""
import base64
import json
import pathlib
import sys
import time
import urllib.error
import urllib.request

RAIZ = pathlib.Path(__file__).resolve().parent.parent
RACCONTI = RAIZ / 'flutter_app' / 'assets' / 'racconti.json'

SERVIDOR = 'https://api.elevenlabs.io/v1/text-to-speech'

# El mismo que se usó para las dos novelas. Es el que entiende italiano de
# verdad; los modelos sólo-inglés leen "gli" como se escribe.
MODELO = 'eleven_multilingual_v2'

INTENTOS = 4


def cuentos():
    """Los catorce sueltos: los que no son capítulo de una novela."""
    datos = json.loads(RACCONTI.read_text())
    return [r for r in datos['racconti'] if not r.get('serie')]


def pedir(voz, texto):
    """El audio y la alineación carácter por carácter."""
    cuerpo = json.dumps({
        'text': texto,
        'model_id': MODELO,
    }).encode()
    pedido = urllib.request.Request(
        f'{SERVIDOR}/{voz}/with-timestamps',
        data=cuerpo,
        headers={'Content-Type': 'application/json'},
    )
    with urllib.request.urlopen(pedido, timeout=300) as respuesta:
        return json.loads(respuesta.read())


def tiempos(lineas, alineacion):
    """En qué segundo empieza y termina cada renglón.

    La alineación viene por carácter sobre el texto entero, que es los
    renglones pegados con saltos de línea. Así que se recorre contando
    caracteres: el renglón i ocupa desde donde terminó el anterior más
    uno (el salto) hasta esa posición más su largo.

    Se calcula y no se estima: estimar por proporción de caracteres
    parece razonable hasta que una frase tiene una pausa larga y todo lo
    que sigue queda corrido medio segundo.
    """
    empiezan = alineacion['character_start_times_seconds']
    terminan = alineacion['character_end_times_seconds']
    cuantos = len(alineacion['characters'])

    marcas = []
    donde = 0
    for linea in lineas:
        desde = min(donde, cuantos - 1)
        hasta = min(donde + len(linea) - 1, cuantos - 1)
        marcas.append((round(empiezan[desde], 2), round(terminan[hasta], 2)))
        # +1 por el salto de línea que los separa.
        donde += len(linea) + 1
    return marcas


def grabar(voz, carpeta, cual, lineas):
    texto = '\n'.join(lineas)
    for intento in range(1, INTENTOS + 1):
        try:
            respuesta = pedir(voz, texto)
            break
        except urllib.error.HTTPError as error:
            # 401 y 422 no se arreglan esperando: la voz no existe, o la
            # clave no alcanza. Reintentar sólo gasta tiempo.
            if error.code in (401, 403, 422):
                raise SystemExit(
                    f'{cual}: el servidor contestó {error.code}. '
                    f'{error.read().decode()[:200]}')
            if intento == INTENTOS:
                raise
            print(f'  {cual}: falló ({error.code}), reintento {intento}',
                  file=sys.stderr)
            time.sleep(5 * intento)
        except urllib.error.URLError as error:
            if intento == INTENTOS:
                raise
            print(f'  {cual}: falló ({error.reason}), reintento {intento}',
                  file=sys.stderr)
            time.sleep(5 * intento)

    audio = base64.b64decode(respuesta['audio_base64'])
    (carpeta / f'{cual}.mp3').write_bytes(audio)

    marcas = tiempos(lineas, respuesta['alignment'])
    (carpeta / f'{cual}.json').write_text(json.dumps({
        'id': cual,
        'voz': voz,
        'renglones': [
            {'t': linea, 'desde': desde, 'hasta': hasta}
            for linea, (desde, hasta) in zip(lineas, marcas)
        ],
    }, ensure_ascii=False, indent=2) + '\n')
    return len(audio), marcas[-1][1]


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    voz, carpeta = sys.argv[1], pathlib.Path(sys.argv[2])
    cuales = set(sys.argv[3:])
    carpeta.mkdir(parents=True, exist_ok=True)

    total = 0
    for cuento in cuentos():
        cual = cuento['id']
        if cuales and cual not in cuales:
            continue
        lineas = [l['it'] for l in cuento['lineas']]
        pesa, dura = grabar(voz, carpeta, cual, lineas)
        total += sum(len(l) for l in lineas)
        print(f'{cual}: {len(lineas)} renglones, {dura:.1f} s, '
              f'{pesa // 1024} KB')
    print(f'\n{total} caracteres gastados')


if __name__ == '__main__':
    main()
