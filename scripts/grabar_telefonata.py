"""Graba «Una telefonata» con una voz por personaje.

Es el único racconto que no se puede grabar de un tirón como los otros
trece. Es un diálogo: los renglones arrancan con «Marco:» y «Paolo:», y
leído por una sola voz suena a una persona leyendo un guion. Con dos
voces se entiende quién habla sin que nadie lo anuncie.

Son dos varones, así que no sirve la voz de mujer de los otros cuentos.
Marco usa la misma que narra Olbia, Cagliari y Palermo, donde habla en
primera persona: el mismo personaje con el mismo actor.

Cada renglón se pide por separado y después se pegan en un solo mp3, con
un silencio corto en el medio. De ahí salen los tiempos: el renglón i
empieza donde terminó el i-1 más el silencio, y dura lo que mide su
propio archivo.

El pegado pasa por PCM y no se hace mp3 con mp3. Pegando los mp3
directo, el archivo final salía 1,8 segundos más corto que la suma de
los pedazos: cada mp3 trae unos milisegundos de relleno del codificador
que la unión se come. Sobre 48 pedazos eso son casi dos segundos de
corrimiento, y como los tiempos se calculan sumando, los últimos
renglones quedaban marcados donde no suenan. Decodificar todo a wav,
pegar y codificar una sola vez al final hace que la suma sea exacta.

El nombre del personaje no se manda a grabar —nadie dice «Marco dos
puntos» en una llamada— pero sí queda en el texto del catálogo, que es
el que se lee en pantalla.

    python3 scripts/grabar_telefonata.py VOZ_MARCO VOZ_PAOLO CARPETA
"""
import json
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

RAIZ = pathlib.Path(__file__).resolve().parent.parent
RACCONTI = RAIZ / 'flutter_app' / 'assets' / 'racconti.json'
CUAL = 'una-telefonata'

SERVIDOR = 'https://api.elevenlabs.io/v1/text-to-speech'
MODELO = 'eleven_multilingual_v2'
INTENTOS = 4

# El silencio entre un renglón y el siguiente.
SILENCIO = 0.35

QUIEN = re.compile(r'^([A-ZÀ-Ý][\wÀ-ÿ]*):\s*(.*)$')


def pedir(voz, texto):
    cuerpo = json.dumps({'text': texto, 'model_id': MODELO}).encode()
    pedido = urllib.request.Request(
        f'{SERVIDOR}/{voz}',
        data=cuerpo,
        headers={'Content-Type': 'application/json'},
    )
    for intento in range(1, INTENTOS + 1):
        try:
            with urllib.request.urlopen(pedido, timeout=300) as respuesta:
                return respuesta.read()
        except urllib.error.HTTPError as error:
            if error.code in (401, 403, 422):
                raise SystemExit(
                    f'el servidor contestó {error.code}: '
                    f'{error.read().decode()[:200]}')
            if intento == INTENTOS:
                raise
            time.sleep(5 * intento)
        except urllib.error.URLError:
            if intento == INTENTOS:
                raise
            time.sleep(5 * intento)


def cuantoDura(mp3):
    hecho = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
         '-of', 'csv=p=0', str(mp3)],
        capture_output=True, text=True, check=True)
    return float(hecho.stdout.strip())


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    deMarco, dePaolo, carpeta = sys.argv[1], sys.argv[2], pathlib.Path(
        sys.argv[3])
    sueltos = carpeta / 'telefonata'
    sueltos.mkdir(parents=True, exist_ok=True)

    datos = json.loads(RACCONTI.read_text())
    cuento = [r for r in datos['racconti'] if r['id'] == CUAL][0]
    lineas = [l['it'] for l in cuento['lineas']]

    gastado = 0
    pedazos = []
    for i, linea in enumerate(lineas):
        marca = QUIEN.match(linea)
        if marca is None:
            raise SystemExit(f'renglón {i + 1} sin personaje: «{linea}»')
        personaje, dice = marca[1], marca[2]
        voz = deMarco if personaje == 'Marco' else dePaolo

        trozo = sueltos / f'{i:02d}.mp3'
        if not trozo.exists():
            trozo.write_bytes(pedir(voz, dice))
            gastado += len(dice)
        # A PCM para que pegarlos no pierda nada.
        onda = sueltos / f'{i:02d}.wav'
        subprocess.run(
            ['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', str(trozo),
             '-ac', '1', '-ar', '44100', str(onda)],
            check=True, stdin=subprocess.DEVNULL)
        pedazos.append((onda, cuantoDura(onda)))
        print(f'{i + 1:3}/{len(lineas)}  {personaje:6} {dice[:44]}')

    # El silencio que separa los turnos, hecho una vez y reusado.
    silencio = sueltos / 'silencio.wav'
    subprocess.run(
        ['ffmpeg', '-nostdin', '-v', 'error', '-y', '-f', 'lavfi',
         '-i', 'anullsrc=r=44100:cl=mono', '-t', str(SILENCIO),
         str(silencio)],
        check=True, stdin=subprocess.DEVNULL)

    lista = sueltos / 'orden.txt'
    renglones = []
    donde = 0.0
    with lista.open('w') as f:
        for i, (trozo, dura) in enumerate(pedazos):
            if i:
                f.write(f"file '{silencio.resolve()}'\n")
                donde += SILENCIO
            f.write(f"file '{trozo.resolve()}'\n")
            renglones.append({
                't': lineas[i],
                'desde': round(donde, 2),
                'hasta': round(donde + dura, 2),
            })
            donde += dura

    entero = carpeta / f'{CUAL}.mp3'
    subprocess.run(
        ['ffmpeg', '-nostdin', '-v', 'error', '-y', '-f', 'concat', '-safe',
         '0', '-i', str(lista), '-codec:a', 'libmp3lame', '-b:a', '64k',
         '-ac', '1', '-ar', '44100', str(entero)],
        check=True, stdin=subprocess.DEVNULL)

    # Lo que se calculó tiene que coincidir con lo que quedó. Si no,
    # algo del pegado volvió a comerse milisegundos y los renglones del
    # final están marcados donde no suenan.
    medido = cuantoDura(entero)
    calculado = renglones[-1]['hasta']
    if abs(medido - calculado) > 0.3:
        raise SystemExit(
            f'el audio dura {medido:.2f} s y los tiempos llegan a '
            f'{calculado:.2f} s: no coinciden, no se escribe el json')

    (carpeta / f'{CUAL}.json').write_text(json.dumps({
        'id': CUAL,
        'voz': f'{deMarco} (Marco) · {dePaolo} (Paolo)',
        'renglones': renglones,
    }, ensure_ascii=False, indent=2) + '\n')

    print(f'\n{entero.name}: {len(lineas)} renglones, '
          f'{cuantoDura(entero):.1f} s, {entero.stat().st_size // 1024} KB')
    print(f'{gastado} caracteres gastados')


if __name__ == '__main__':
    main()
