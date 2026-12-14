#!/usr/bin/env python3
"""Escribe scripts/un_capitulo_colab.ipynb: graba un capítulo suelto.

    python3 scripts/armar_cuaderno_capitulo.py

El cuaderno grande hace los diez capítulos de una. Sirve para la primera vez,
pero cuando uno sale mal obliga a rehacer de más y a revisar diez cosas
juntas. Éste hace uno solo: se sube el .txt del capítulo y devuelve el mp3 y
el json de tiempos, que es lo que come armar_novela.py.

Como no lleva texto adentro, no hay copia que se quede vieja: el .txt lo
escribe `armar_cuaderno_novela.py <novela> --txt` desde racconti.json.

Lo que este cuaderno arregla del grande: su control de fragmentos trabados
—el modelo entrando en bucle— se salteaba los títulos, porque sólo miraba
fragmentos de más de 40 caracteres y un título tiene 30. Ahí aparecieron los
tres bucles que encontramos. Acá se miran todos, se reintenta más veces y al
final se imprime la lista de los que quedaron dudosos, con su número, para
rehacer sólo ésos.
"""

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

INSTALAR = '''\
!apt-get -qq install -y ffmpeg > /dev/null
!pip install -q -U qwen-tts
import os
os.environ["PYTORCH_CUDA_ALLOC_CONF"] = "expandable_segments:True"
import torch
print("GPU:", torch.cuda.get_device_name(0) if torch.cuda.is_available() else "NO HAY GPU: activala en Entorno de ejecución")
'''

CAPITULO = '''\
from google.colab import drive, files
import json, os, shutil, subprocess
drive.mount("/content/drive")

VELOCIDAD = 1.0    # 1.0 = como sale. Más bajo = más lento
TOPE = 140         # cuántos caracteres entran en un fragmento

DIR = "/content/drive/MyDrive/audiolibro/un_capitulo"
for d in (f"{DIR}/partes", f"{DIR}/voces"): os.makedirs(d, exist_ok=True)

# El .txt lleva un renglón por frase. El primero es el título que se lee en
# voz alta («Capitolo uno. Il testamento.») y no cuenta como frase: en el
# json de tiempos queda con la lista de renglones vacía, igual que antes.
print("Elegí el .txt del capítulo:")
subido = files.upload()
NOMBRE = list(subido)[0]
ID = os.path.splitext(NOMBRE)[0]
LINEAS = [l.strip() for l in subido[NOMBRE].decode("utf-8").splitlines() if l.strip()]

FRAGS = [{"texto": LINEAS[0], "lineas": []}]
for i, frase in enumerate(LINEAS[1:]):
    ultimo = FRAGS[-1]
    if ultimo["lineas"] and len(ultimo["texto"]) + 1 + len(frase) <= TOPE:
        ultimo["texto"] += " " + frase
        ultimo["lineas"].append(i)
    else:
        FRAGS.append({"texto": frase, "lineas": [i]})

print(f"\\n{ID}: {len(LINEAS) - 1} frases en {len(FRAGS)} fragmentos")
for i, f in enumerate(FRAGS):
    print(f"  {i:2}  {len(f['texto']):3} car  {f['texto'][:64]}")
'''

VOZ_CREAR = '''\
import gc, torch
import soundfile as sf
from IPython.display import Audio, display
from qwen_tts import Qwen3TTSModel

OTRAS_VOCES = False   # True = tirar la voz guardada y probar cuatro nuevas

VOZ_WAV, VOZ_TXT = f"{DIR}/voz_narratore.wav", f"{DIR}/voz_narratore.json"
if OTRAS_VOCES:
    for f in [VOZ_WAV, VOZ_TXT] + [f"{DIR}/voces/{x}" for x in os.listdir(f"{DIR}/voces")]:
        if os.path.exists(f): os.remove(f)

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

if os.path.exists(VOZ_WAV):
    # Ya hay una guardada en Drive: se usa ésa y no se pregunta nada.
    print("Ya hay una voz guardada, se usa ésta. Para cambiarla, OTRAS_VOCES = True.")
    display(Audio(VOZ_WAV))
else:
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
    for i, (nombre, _) in enumerate(VOCES, 1):
        print(f"Voz {i} - {nombre}")
        display(Audio(f"{DIR}/voces/voz_{i}.wav"))
'''

VOZ_ELEGIR = '''\
VOZ = 0   # si arriba sonaron cuatro, poné acá el número de la que querés

if not os.path.exists(VOZ_WAV):
    if not VOZ:
        raise SystemExit("Escuchá las cuatro de arriba y poné su número en VOZ, acá.")
    shutil.copy(f"{DIR}/voces/voz_{VOZ}.wav", VOZ_WAV)
    with open(VOZ_TXT, "w") as f: json.dump({"texto": TEXTO_REF}, f)
    print(f"Guardada la voz {VOZ}: {VOCES[VOZ - 1][0]}. No vuelve a preguntar.")
'''

GRABAR = '''\
import numpy as np

REHACER = []      # números de fragmento a volver a grabar, p.ej. [0, 7]
LOTE = 4          # cuántos graba de una. Si no entran en memoria, baja solo
INTENTOS = 5      # cuántas veces reintentar uno que salió trabado
PAUSA, PAUSA_TITULO = 0.9, 1.5

tipo = torch.bfloat16 if torch.cuda.get_device_capability()[0] >= 8 else torch.float32
modelo = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-Base",
                                       device_map="cuda:0", dtype=tipo, attn_implementation="sdpa")
voz = modelo.create_voice_clone_prompt(ref_audio=VOZ_WAV,
                                       ref_text=json.load(open(VOZ_TXT))["texto"])

def grabar(textos):
    """Graba varios fragmentos de una. 12,5 tokens = 1 segundo: el tope evita
    que uno trabado llene la memoria."""
    tope = int(max(map(len, textos)) / 4 * 12.5) + 50
    with torch.no_grad():
        w, sr = modelo.generate_voice_clone(text=textos, language=["Italian"] * len(textos),
                                            voice_clone_prompt=voz, max_new_tokens=tope)
    return [np.asarray(x, dtype=np.float32) for x in w], sr


def grabar_seguro(textos):
    """Si el lote no entra en la GPU, lo parte al medio y sigue más chico."""
    global LOTE
    try: return grabar(textos)
    except torch.cuda.OutOfMemoryError:
        if len(textos) == 1: raise
    gc.collect(); torch.cuda.empty_cache()
    m = len(textos) // 2; LOTE = max(1, min(LOTE, m))
    print("Memoria llena: sigo con lotes de", LOTE)
    a, sr = grabar_seguro(textos[:m]); b, _ = grabar_seguro(textos[m:])
    return a + b, sr

def trabado(texto, w, sr):
    """Caracteres por segundo fuera de lo normal = se comió palabras o entró
    en bucle.

    Los números salen de medir los 141 fragmentos de la novela que sí
    quedaron bien: van de 6,1 a 16,2 caracteres por segundo. Los trabados
    estaban en 0,7 y 3,2. El 5 y el 24 dejan margen de los dos lados; con
    esos límites, ninguno de los 141 buenos se marca.

    Se miran TODOS los fragmentos, el título incluido. El cuaderno grande
    sólo miraba los de más de 40 caracteres, y un título tiene 30: por eso
    los tres bucles que encontramos cayeron justo en títulos."""
    cps = len(texto) / (len(w) / sr)
    return not 5 < cps < 24, round(cps, 1)

ruta = lambda i: f"{DIR}/partes/{ID}_{i:03d}.wav"
for i in REHACER:
    if os.path.exists(ruta(i)): os.remove(ruta(i))

pendientes = [i for i in range(len(FRAGS)) if not os.path.exists(ruta(i))]
dudosos, hechos = [], 0
while hechos < len(pendientes):
    ids = pendientes[hechos:hechos + LOTE]
    ws, sr = grabar_seguro([FRAGS[i]["texto"] for i in ids])
    for i, w in zip(ids, ws):
        texto = FRAGS[i]["texto"]
        mal, cps = trabado(texto, w, sr)
        # Los reintentos van de a uno: no tiene sentido volver a grabar los
        # del lote que ya salieron bien.
        intento = 1
        while mal and intento < INTENTOS:
            intento += 1
            print(f"  fragmento {i}: {cps} car/s, lo repito ({intento} de {INTENTOS})")
            w = grabar_seguro([texto])[0][0]
            mal, cps = trabado(texto, w, sr)
        if mal:
            dudosos.append((i, cps))
            print(f"  fragmento {i}: quedó en {cps} car/s después de {INTENTOS} intentos")
        silencio = np.zeros(int((PAUSA_TITULO if i == 0 else PAUSA) * sr), np.float32)
        sf.write(ruta(i), np.concatenate([w, silencio]), sr, format="WAV", subtype="PCM_16")
        print(f"  {i:2}/{len(FRAGS) - 1}  {len(w) / sr:5.1f}s  {cps:5.1f} car/s")
    hechos += len(ids)

# Pegar todo y dejar el mp3 y los tiempos
with open("/content/lista.txt", "w") as f:
    for i in range(len(FRAGS)): f.write(f"file '{ruta(i)}'\\n")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0",
                "-i", "/content/lista.txt", "-af", f"atempo={VELOCIDAD},loudnorm=I=-20:TP=-2:LRA=11",
                "-ar", "44100", "-ac", "1", "-b:a", "128k", f"{DIR}/{ID}.mp3"], check=True)
t, tiempos = 0.0, []
for i, f in enumerate(FRAGS):
    tiempos.append({"t": round(t / VELOCIDAD, 2), "lineas": f["lineas"]})
    t += sf.info(ruta(i)).duration
with open(f"{DIR}/{ID}.json", "w") as f:
    json.dump({"id": ID, "fragmentos": tiempos}, f)

print(f"\\nListo: {ID}.mp3, {t / VELOCIDAD / 60:.1f} minutos.")
if dudosos:
    print("\\nESCUCHAR ESTOS, quedaron raros:", [i for i, _ in dudosos])
    print("Para rehacerlos: REHACER =", [i for i, _ in dudosos], "y correr esta celda otra vez.")
else:
    print("Ningún fragmento quedó raro.")
display(Audio(f"{DIR}/{ID}.mp3"))
'''

BAJAR = '''\
files.download(f"{DIR}/{ID}.mp3")
files.download(f"{DIR}/{ID}.json")
'''


def main():
    celdas = []
    md = lambda t: celdas.append({'cell_type': 'markdown', 'metadata': {},
                                  'source': t.splitlines(keepends=True)})
    code = lambda t: celdas.append({'cell_type': 'code', 'metadata': {},
                                    'execution_count': None, 'outputs': [],
                                    'source': t.splitlines(keepends=True)})

    md('# Un capítulo a la vez\n\n'
       '1. **Entorno de ejecución → Cambiar tipo → GPU T4**\n'
       '2. **Entorno de ejecución → Ejecutar todas**, aceptá Drive y elegí el `.txt`\n'
       '3. La primera vez se para para que elijas la voz. Después queda guardada en\n'
       '   Drive y no vuelve a preguntar.\n\n'
       'El `.txt` lleva **un renglón por frase**, y el primero es el título que se\n'
       'lee en voz alta. Lo escribe `scripts/armar_cuaderno_novela.py <novela> --txt`\n'
       'desde `racconti.json`, así no hay dos textos distintos dando vueltas.\n\n'
       'Al final dice si algún fragmento quedó raro, con su número, para rehacer\n'
       'sólo ése con `REHACER`.\n')
    md('## 1. Instalar')
    code(INSTALAR)
    md('## 2. Drive y el capítulo')
    code(CAPITULO)
    md('## 3. La voz\n'
       'Si ya hay una guardada en Drive la usa y sigue de largo. Si no, suenan '
       'cuatro y se elige en la celda de abajo.')
    code(VOZ_CREAR)
    md('## 4. Elegir la voz (sólo la primera vez)')
    code(VOZ_ELEGIR)
    md('## 5. Grabar')
    code(GRABAR)
    md('## 6. Bajar el resultado')
    code(BAJAR)

    cuaderno = {'cells': celdas,
                'metadata': {'accelerator': 'GPU',
                             'colab': {'provenance': [], 'gpuType': 'T4'},
                             'kernelspec': {'display_name': 'Python 3', 'name': 'python3'},
                             'language_info': {'name': 'python'}},
                'nbformat': 4, 'nbformat_minor': 0}
    salida = RAIZ / 'scripts' / 'un_capitulo_colab.ipynb'
    salida.write_text(json.dumps(cuaderno, ensure_ascii=False, indent=1) + '\n')
    print(f'{salida.relative_to(RAIZ)}: {len(celdas)} celdas')


if __name__ == '__main__':
    main()
