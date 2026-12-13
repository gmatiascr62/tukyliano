#!/usr/bin/env python3
"""Arma el cuaderno de Colab que graba las voces de una novela.

    python3 scripts/armar_cuaderno_novela.py ferrante

El cuaderno lleva el texto adentro, porque en Colab no hay repo: se abre y se
ejecuta. El problema de eso es que era una tercera copia de la novela, escrita
a mano, que se queda vieja en silencio cuando se corrige una frase. Acá el
texto sale de racconti.json y el cuaderno se vuelve a generar, así que no puede
faltarle nada.

Lo que el cuaderno le dicta al modelo no es igual, letra por letra, a lo que se
lee en la app: los años se escriben con palabras, porque «1990» el modelo lo
lee mal. Esa es la única diferencia y la hace `en_palabras`, acá abajo. Un
assert comprueba que, sacando los años, el texto hablado sea idéntico al
escrito.

Los renglones se juntan en fragmentos de hasta 140 caracteres sin partir
ninguno. Cada fragmento se graba de una y después se pegan: fragmentos más
largos hacen que el modelo se pierda, y más cortos cortan la entonación.

OJO con lo que el modelo se come. Qwen3-TTS a veces saltea una palabra, casi
siempre la primera del fragmento, y no avisa. No es determinista: la misma
palabra en el mismo lugar sale bien una vez y mal otra. Después de grabar hay
que escuchar; `scripts/revisar_voces.py` hace esa comparación sola.
"""

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ASSETS = RAIZ / 'flutter_app' / 'assets'
TOPE = 140

# Igual que en armar_novela.py, pero acá hace falta además la plantilla.
NOVELAS = {
    'ferrante': {
        'serie': 'il-segreto-dei-ferrante',
        'titulo': 'Il segreto dei Ferrante',
        'cuaderno': 'ferrante_novela_colab.ipynb',
        'carpeta_drive': 'ferrante_novela',
    },
}
# Tuky no está acá a propósito. La plantilla trae la descripción del narrador
# de los Ferrante —«mystery novel set among Tuscan vineyards»— y su audio ya
# está hecho con otra voz. Generarle un cuaderno desde esta plantilla se la
# cambiaría sin que se note. Para sumarlo hace falta el texto del narrador que
# se usó, que no está en el repo.

UNO_A_VEINTE = [
    'zero', 'uno', 'due', 'tre', 'quattro', 'cinque', 'sei', 'sette', 'otto',
    'nove', 'dieci', 'undici', 'dodici', 'tredici', 'quattordici', 'quindici',
    'sedici', 'diciassette', 'diciotto', 'diciannove',
]
DECENAS = {2: 'venti', 3: 'trenta', 4: 'quaranta', 5: 'cinquanta',
           6: 'sessanta', 7: 'settanta', 8: 'ottanta', 9: 'novanta'}


def en_palabras(n):
    """Un número en italiano. Alcanza hasta 9999, que es lo que hay: años."""
    if n < 20:
        return UNO_A_VEINTE[n]
    if n < 100:
        d, u = divmod(n, 10)
        base = DECENAS[d]
        if u == 0:
            return base
        # venti + uno = ventuno; venti + otto = ventotto: se cae la vocal.
        if u in (1, 8):
            base = base[:-1]
        return base + UNO_A_VEINTE[u]
    if n < 1000:
        c, r = divmod(n, 100)
        cien = 'cento' if c == 1 else UNO_A_VEINTE[c] + 'cento'
        if r == 0:
            return cien
        resto = en_palabras(r)
        # cento + ottanta = centottanta: la o de «cento» se cae ante vocal.
        if resto[0] in 'aeiou':
            cien = cien[:-1]
        return cien + resto
    m, r = divmod(n, 1000)
    mil = 'mille' if m == 1 else en_palabras(m) + 'mila'
    return mil if r == 0 else mil + en_palabras(r)


AÑO = r'1[5-9]\d\d|20\d\d'


def años_en_palabras(texto):
    """1990 -> millenovecentonovanta. Sólo años de cuatro cifras.

    Un rango como «1941-2024», que es lo que hay escrito en una lápida, pasa a
    llevar coma: con el guión el modelo pega los dos años sin respirar.
    """
    texto = re.sub(rf'\b({AÑO})-({AÑO})\b',
                   lambda m: f'{en_palabras(int(m[1]))}, {en_palabras(int(m[2]))}',
                   texto)
    return re.sub(rf'\b({AÑO})\b',
                  lambda m: en_palabras(int(m.group())), texto)


def fragmentar(lineas):
    """Junta renglones enteros en fragmentos de hasta TOPE caracteres."""
    frags = []
    for i, texto in enumerate(lineas):
        hablado = años_en_palabras(texto)
        if frags and len(frags[-1]['texto']) + 1 + len(hablado) <= TOPE:
            frags[-1]['texto'] += ' ' + hablado
            frags[-1]['lineas'].append(i)
        else:
            frags.append({'texto': hablado, 'lineas': [i]})
    return frags


def novela(cual):
    quien = NOVELAS[cual]
    cuentos = json.loads((ASSETS / 'racconti.json').read_text())['racconti']
    caps = [c for c in cuentos if c.get('serie') == quien['serie']]
    if not caps:
        raise SystemExit(f"racconti.json no tiene la serie {quien['serie']}")
    salida = []
    for n, c in enumerate(caps, 1):
        sin_prefijo = re.sub(r'^Capitolo \d+ · ', '', c['titulo'])
        lineas = [l['it'] for l in c['lineas']]
        frags = [{'texto': f'Capitolo {en_palabras(n)}. {sin_prefijo}.',
                  'lineas': []}]
        frags += fragmentar(lineas)

        # Que no se haya perdido ni un renglón, ni una palabra.
        cubiertos = [i for f in frags for i in f['lineas']]
        assert cubiertos == list(range(len(lineas))), (
            f"{c['id']}: los fragmentos no cubren el capítulo; "
            f"{len(cubiertos)} renglones de {len(lineas)}")
        hablado = ' '.join(f['texto'] for f in frags[1:])
        esperado = años_en_palabras(' '.join(lineas))
        assert hablado == esperado, (
            f"{c['id']}: lo que se dicta no es el texto de la novela. "
            f"{len(hablado)} caracteres contra {len(esperado)}")

        salida.append({'id': c['id'], 'titulo': c['titulo'], 'frags': frags})
    return quien, salida


# ---------------------------------------------------------------------------
# El cuaderno. Las celdas de código van acá y no en un .ipynb aparte que haya
# que mantener al lado: con dos archivos, uno se queda viejo.

INSTALAR = '''\
!apt-get -qq install -y sox ffmpeg > /dev/null
!pip install -q -U qwen-tts
import os
os.environ["PYTORCH_CUDA_ALLOC_CONF"] = "expandable_segments:True"
import torch
print("GPU:", torch.cuda.get_device_name(0) if torch.cuda.is_available() else "NO HAY GPU: activala en Entorno de ejecución")
'''

VOZ = '''\
import gc, torch
import soundfile as sf
from IPython.display import Audio, display
from qwen_tts import Qwen3TTSModel

CAMBIAR_VOZ = False   # True = tirar la voz ya elegida y volver a probar las cuatro

# Si los botones no andan, poné acá el número y volvé a correr SOLO esta celda.
A_MANO = 0

LENTO = (" Native Italian speaker with a standard Italian accent. Speaks very slowly and calmly, with long pauses "
         "between sentences, pronouncing every word clearly, as if reading aloud to someone who is learning Italian.")
VOCES = [
    ("Narrador grave", "Mature man, about 55 years old, deep, warm and slightly husky voice, "
     "the narrator of an elegant mystery novel set among Tuscan vineyards. Serious and quietly intriguing."),
    ("Narrador cálido", "Man around 40, warm, clear and friendly baritone voice, a patient storyteller "
     "who makes every scene easy to follow."),
    ("Narradora serena", "Woman around 45, warm, low and velvety voice, calm and elegant, "
     "the narrator of a family mystery, gently suspenseful."),
    ("Narradora clara", "Woman around 35, clear, bright and gentle voice, a patient and kind storyteller, "
     "like a teacher reading a novel to her class."),
]
# La voz copia el ritmo de esta muestra: frases cortas, con pausas
TEXTO_REF = ("Pioveva sulla collina. La villa era silenziosa. Nessuno parlava. "
             "Poi, piano piano, qualcuno aprì la porta. E tutti si voltarono.")

VOZ_WAV, VOZ_TXT = f"{DIR}/voz_narratore.wav", f"{DIR}/voz_narratore.json"
ELEGIDA = f"{DIR}/voces/elegida.json"
if CAMBIAR_VOZ:
    for f in (VOZ_WAV, VOZ_TXT, ELEGIDA):
        if os.path.exists(f): os.remove(f)

# Las cuatro muestras se hacen una sola vez y quedan en Drive.
if not os.path.exists(f"{DIR}/voces/voz_{len(VOCES)}.wav"):
    tipo = torch.bfloat16 if torch.cuda.get_device_capability()[0] >= 8 else torch.float32
    disenio = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign",
                                            device_map="cuda:0", dtype=tipo, attn_implementation="sdpa")
    for i, (_, como) in enumerate(VOCES, 1):
        with torch.no_grad():
            wavs, sr = disenio.generate_voice_design(text=TEXTO_REF, language="Italian",
                                                     instruct=como + LENTO, max_new_tokens=500)
        sf.write(f"{DIR}/voces/voz_{i}.wav", wavs[0], sr)
    del disenio; gc.collect(); torch.cuda.empty_cache()

def quedarse_con(n):
    """Deja fija la voz n para toda la novela."""
    with open(ELEGIDA, "w") as f: json.dump({"voz": n}, f)
    shutil.copy(f"{DIR}/voces/voz_{n}.wav", VOZ_WAV)
    with open(VOZ_TXT, "w") as f: json.dump({"texto": TEXTO_REF}, f)

if A_MANO:
    quedarse_con(A_MANO)
elif os.path.exists(ELEGIDA) and not os.path.exists(VOZ_WAV):
    quedarse_con(json.load(open(ELEGIDA))["voz"])

if os.path.exists(VOZ_WAV):
    print("Esta es la voz de toda la novela. Para cambiarla, CAMBIAR_VOZ = True.")
    display(Audio(VOZ_WAV))
else:
    # Escuchás las cuatro y elegís acá mismo, con el botón de abajo de cada una.
    try:
        import ipywidgets as widgets
    except ImportError:
        widgets = None
    for i, (nombre, _) in enumerate(VOCES, 1):
        print(f"Voz {i} - {nombre}")
        display(Audio(f"{DIR}/voces/voz_{i}.wav"))
        if widgets:
            b = widgets.Button(description=f"Quiero la {i}: {nombre}",
                               layout=widgets.Layout(width="260px"))
            salida = widgets.Output()
            def tocado(_, n=i, s=salida):
                quedarse_con(n)
                with s: print(f"Listo: voz {n}. Ahora «Entorno de ejecución → Ejecutar todas».")
            b.on_click(tocado)
            display(widgets.VBox([b, salida]))
        print()
    if widgets:
        raise SystemExit("Escuchá las cuatro, tocá el botón de la que te guste y después «Ejecutar todas».")
    raise SystemExit("Escuchá las cuatro, poné su número en A_MANO (arriba, en esta misma celda) y corré esta celda.")
'''

AJUSTES = '''\
from google.colab import drive
import json, os, shutil
drive.mount("/content/drive")

VELOCIDAD = 0.90           # 1.0 = como sale. Más bajo = más lento. Menos de 0.80 suena estirado
CAPITULOS = range(1, {cuantos})   # para hacer solo algunos: [1, 2]

# Para rehacer fragmentos sueltos que salieron mal: {{capítulo: [fragmentos]}}.
# Se borran esos pedazos y el mp3 de ese capítulo, así se vuelven a grabar.
# El modelo no es determinista: el mismo texto sale bien una vez y mal otra,
# así que casi siempre alcanza con volver a tirarlo, sin tocar el texto.
# Los que se comieron una palabra en la primera tanda de voces fueron:
#     REHACER = {{1: [3, 9], 2: [2], 6: [5], 8: [1]}}
REHACER = {{}}

DIR = "/content/drive/MyDrive/audiolibro/{carpeta}"
MP3 = f"{{DIR}}/mp3_velocidad_{{round(VELOCIDAD * 100)}}"
for d in (f"{{DIR}}/partes", f"{{DIR}}/voces", MP3): os.makedirs(d, exist_ok=True)

NOVELA = json.loads(r"""
{texto}
"""
)
print(len(NOVELA), "capítulos")

for _c, _frags in REHACER.items():
    for _i in _frags:
        _w = f"{{DIR}}/partes/c{{_c:02d}}_{{_i:03d}}.wav"
        if os.path.exists(_w): os.remove(_w); print("borrado", os.path.basename(_w))
    _m = f"{{MP3}}/{{NOVELA[_c - 1]['id']}}.mp3"
    if os.path.exists(_m): os.remove(_m); print("borrado", os.path.basename(_m))
'''


def armar(cual):
    quien, caps = novela(cual)
    plantilla = json.loads((RAIZ / 'scripts' / 'plantilla_colab.json').read_text())
    celdas = []

    def md(texto):
        celdas.append({'cell_type': 'markdown', 'metadata': {},
                       'source': texto.splitlines(keepends=True)})

    def code(texto):
        celdas.append({'cell_type': 'code', 'metadata': {}, 'execution_count': None,
                       'outputs': [], 'source': texto.splitlines(keepends=True)})

    md(f"# {quien['titulo']}: los {len(caps)} capítulos, narrados despacio\n\n"
       "1. **Entorno de ejecución → Cambiar tipo → GPU T4**\n"
       "2. **Entorno de ejecución → Ejecutar todas**, y aceptá el permiso de Drive\n"
       "3. Se para en la celda 3 y te hace escuchar cuatro narradores. Tocá el "
       "botón de abajo del que te guste y volvé a hacer **Ejecutar todas**.\n\n"
       "Si se corta, volvé a hacer **Ejecutar todas**: sigue donde quedó.\n\n"
       "Este cuaderno lo escribe `scripts/armar_cuaderno_novela.py` a partir de\n"
       "`racconti.json`. No editar el texto acá: se corrige en la novela y se\n"
       "vuelve a generar, si no las dos copias se separan.\n")
    md('## 1. Instalar')
    code(INSTALAR)
    md('## 2. Drive y texto')
    code(AJUSTES.format(
        cuantos=len(caps) + 1, carpeta=quien['carpeta_drive'],
        texto=json.dumps(caps, ensure_ascii=False, indent=1)))
    md('## 3. Elegir el narrador')
    code(VOZ)
    md('## 4. Generar los capítulos\n'
       'Cada MP3 aparece en Drive apenas termina, así que podés ir escuchando.')
    code(plantilla['generar'])
    md('## 5. Juntar todo en un .zip')
    code(plantilla['zip'].replace('@@NOMBRE@@', quien['carpeta_drive']))

    cuaderno = {
        'cells': celdas,
        'metadata': {'accelerator': 'GPU',
                     'colab': {'provenance': [], 'gpuType': 'T4'},
                     'kernelspec': {'display_name': 'Python 3', 'name': 'python3'},
                     'language_info': {'name': 'python'}},
        'nbformat': 4, 'nbformat_minor': 0,
    }
    salida = RAIZ / 'scripts' / quien['cuaderno']
    salida.write_text(json.dumps(cuaderno, ensure_ascii=False, indent=1) + '\n')
    frags = sum(len(c['frags']) for c in caps)
    print(f"{salida.relative_to(RAIZ)}: {len(caps)} capítulos, {frags} fragmentos, "
          f"{sum(len(l) for c in caps for f in c['frags'] for l in [f['texto']])} caracteres")


if __name__ == '__main__':
    if len(sys.argv) != 2 or sys.argv[1] not in NOVELAS:
        raise SystemExit(f'novelas: {", ".join(NOVELAS)}')
    armar(sys.argv[1])
