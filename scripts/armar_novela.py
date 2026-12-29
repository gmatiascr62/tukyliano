#!/usr/bin/env python3
"""Arma el catálogo de una novela para la sección Escuchar.

    python3 scripts/armar_novela.py NOVELA CARPETA

NOVELA es una de las claves de NOVELAS, acá abajo. CARPETA tiene, por
capítulo, NN.mp3 y NN.json, que es lo que deja el cuaderno de Colab que hizo
las voces. Los MP3 son los mismos que están en la rama de audios de esa
novela, de donde los baja la app.

El texto sale de racconti.json y no de acá: es la misma novela que se lee en
Racconti, y con dos copias a mano una se iba a quedar vieja. La otra mitad de
esa decisión es test/catalogo_novela_test.dart, que compara renglón por
renglón y avisa si alguien cambió el texto y no volvió a correr esto.

El JSON del cuaderno dice en qué segundo arranca cada fragmento, y eso es
exacto. Pero un fragmento trae hasta cinco frases. Para separarlas se buscan
las pausas del audio y se elige el reparto en que a cada frase le toca un
tiempo de voz parejo con su largo.
"""

import itertools
import json
import re
import subprocess
import sys
from pathlib import Path

ASSETS = Path(__file__).resolve().parent.parent / 'flutter_app' / 'assets'
RAMAS = 'https://raw.githubusercontent.com/gmatiascr62/tukyliano'

# Las dos novelas largas. Las dos se leen en Racconti y se escuchan en
# Escuchar, y las dos salen de acá para que no se separen.
NOVELAS = {
    'tuky': {
        'serie': 'tuky-e-il-messaggio-di-domani',
        'salida': 'tuky.json',
        'rama': 'audios-tuky',
        'dibujos': 'tuky',
        'titulo': 'Tuky e il messaggio di domani',
        'credito': 'Novela escrita para Due Parole. La voz de Tuky está '
                   'hecha con inteligencia artificial (Qwen3-TTS).',
    },
    'ferrante': {
        'serie': 'il-segreto-dei-ferrante',
        'salida': 'ferrante.json',
        'rama': 'audios-ferrante',
        'dibujos': 'ferrante',
        'titulo': 'Il segreto dei Ferrante',
        'credito': 'Novela escrita para Due Parole. La voz está hecha con '
                   'inteligencia artificial.',
    },
}

# Qué dibujo va en cada capítulo y con qué empieza la frase que ilustra. El
# dibujo se muestra justo arriba de esa frase. La proporción es ancho / alto.
DIBUJOS = {
    'tuky-01': [
        ('tuky-01-1.jpg', 'Il telefono vibrò'),
        ('tuky-01-2.jpg', "Nell'immagine si vedeva"),
        ('tuky-01-3.jpg', 'Una donna con una borsa gialla'),
        ('tuky-01-4.jpg', 'La ruota davanti'),
        ('tuky-01-5.jpg', 'Lo aiutai ad alzarsi'),
    ],
    'tuky-02': [
        ('tuky-02-1.jpg', 'La seconda fotografia mostrava'),
        ('tuky-02-2.jpg', 'Comprai un caffè'),
        ('tuky-02-3.jpg', 'Corsi verso la ragazza'),
        ('tuky-02-4.jpg', 'Il furgone passò davanti'),
        ('tuky-02-5.jpg', 'Le mostrai la fotografia'),
    ],
    'tuky-03': [
        ('tuky-03-1.jpg', 'La incontrai in un piccolo caffè'),
        ('tuky-03-2.jpg', 'Aprì il computer'),
        ('tuky-03-3.jpg', '«È curioso»'),
        ('tuky-03-4.jpg', 'Giulia ingrandì'),
        ('tuky-03-5.jpg', 'In una riga nascosta'),
    ],
    'tuky-04': [
        ('tuky-04-1.jpg', 'Giulia chiese al proprietario'),
        ('tuky-04-2.jpg', 'Nella registrazione vedemmo'),
        ('tuky-04-3.jpg', 'Alla fine trovammo lo stesso segno'),
        ('tuky-04-4.jpg', 'Orizzonte aveva presentato'),
        ('tuky-04-5.jpg', 'Erano le 21:58'),
    ],
    'tuky-05': [
        ('tuky-05-1.jpg', 'Aprii la porta con prudenza'),
        ('tuky-05-2.jpg', 'Chiamammo il servizio competente'),
        ('tuky-05-3.jpg', 'Dentro c\'erano una vecchia chiavetta'),
        ('tuky-05-4.jpg', 'Una voce maschile diceva'),
        ('tuky-05-5.jpg', 'Giulia cercò il nome'),
        ('tuky-05-6.jpg', 'Quella notte controllai'),
    ],
    'tuky-06': [
        ('tuky-06-1.jpg', 'Il suo vecchio numero'),
        ('tuky-06-2.jpg', 'Giulia trovò il nome di Ferri'),
        ('tuky-06-3.jpg', 'Durante il viaggio osservai'),
        ('tuky-06-4.jpg', 'Ci disse che Ferri'),
        ('tuky-06-5.jpg', 'Ci mostrò una fotografia'),
        ('tuky-06-6.jpg', 'Tornammo a casa con un indirizzo'),
    ],
    'tuky-07': [
        ('tuky-07-1.jpg', 'Una bibliotecaria ci accompagnò'),
        ('tuky-07-2.jpg', 'Disegnò su un foglio'),
        ('tuky-07-3.jpg', 'La bibliotecaria annuì'),
        ('tuky-07-4.jpg', '«Incrocio Porta Nuova'),
        ('tuky-07-5.jpg', 'Sul retro della pagina'),
        ('tuky-07-6.jpg', 'La bibliotecaria ci disse'),
    ],
    'tuky-08': [
        ('tuky-08-1.jpg', 'La nuova fotografia mostrava'),
        ('tuky-08-2.jpg', 'Il giorno seguente arrivammo'),
        ('tuky-08-3.jpg', 'Alle 15:30 un uomo'),
        ('tuky-08-4.jpg', '«Avete trovato il quaderno»'),
        ('tuky-08-5.jpg', 'Analizzava dati del traffico'),
        ('tuky-08-6.jpg', "Un'auto nera si fermò"),
    ],
    'tuky-09': [
        ('tuky-09-1.jpg', 'Uscimmo dalla carrozza'),
        ('tuky-09-2.jpg', 'Giulia tirò la cinghia'),
        ('tuky-09-3.jpg', 'Nessuno ci inseguì'),
        ('tuky-09-4.jpg', 'Ferri ci portò in una piccola officina'),
        ('tuky-09-5.jpg', '«Sono simulazioni visive.'),
        ('tuky-09-6.jpg', 'Ferri ci mostrò un documento'),
    ],
    'tuky-10': [
        ('tuky-10-1.jpg', 'Invece di limitarsi a prevedere'),
        ('tuky-10-2.jpg', '«In pratica»'),
        ('tuky-10-3.jpg', '«Non posso dimostrare'),
        ('tuky-10-4.jpg', '«Tu pubblichi spesso fotografie'),
        ('tuky-10-5.jpg', 'Non avevo considerato'),
        ('tuky-10-6.jpg', 'Quella sera decidemmo'),
    ],
    'tuky-11': [
        ('tuky-11-1.jpg', 'Arrivammo a Milano sotto una pioggia'),
        ('tuky-11-2.jpg', 'Prima di separarci ci consegnò'),
        ('tuky-11-3.jpg', 'Giulia riuscì a contattare Sara'),
        ('tuky-11-4.jpg', 'Sara arrivò in ritardo, con un'),
        ('tuky-11-5.jpg', 'Sara spiegò che NORA era stata'),
        ('tuky-11-6.jpg', 'Quella notte ne arrivò uno.'),
    ],
    'tuky-12': [
        ('tuky-12-1.jpg', 'La fotografia mostrava Giulia davanti'),
        ('tuky-12-2.jpg', 'Rimanemmo in albergo fino alle'),
        ('tuky-12-3.jpg', 'Qualcuno aveva tentato di entrare'),
        ('tuky-12-4.jpg', 'Quando uscimmo, notai un particolare:'),
        ('tuky-12-5.jpg', 'Due operai stavano installando'),
        ('tuky-12-6.jpg', 'Capimmo che la precisione delle'),
    ],
    'tuky-13': [
        ('tuky-13-1.jpg', 'Incontrammo Sara in una biblioteca'),
        ("tuky-13-2.jpg", "«All'inizio SPECCHIO doveva lavorare"),
        ('tuky-13-3.jpg', '«Questo è grave.»'),
        ('tuky-13-4.jpg', 'Nei documenti compariva il nome'),
        ('tuky-13-5.jpg', 'Giulia propose di raccogliere prove'),
        ('tuky-13-6.jpg', 'La sera, sul mio telefono, apparve'),
    ],
    'tuky-14': [
        ('tuky-14-1.jpg', 'La gente camminava, un tram passava'),
        ("tuky-14-2.jpg", "Giulia confrontò l'immagine con"),
        ('tuky-14-3.jpg', '«È una simulazione», concluse.'),
        ("tuky-14-4.jpg", "Un tecnico ci spiegò che l'azienda"),
        ('tuky-14-5.jpg', '«Se il sistema vuole dimostrare'),
        ('tuky-14-6.jpg', 'La sera ricevetti una fotografia'),
    ],
    'tuky-15': [
        ('tuky-15-1.jpg', 'Passai la notte a osservare la'),
        ("tuky-15-2.jpg", "Mostrammo l'immagine a Ferri durante"),
        ('tuky-15-3.jpg', 'Copiammo tutte le fotografie su'),
        ('tuky-15-4.jpg', 'Non ricevemmo nuovi messaggi.'),
        ('tuky-15-5.jpg', 'Quando lo riaccendemmo, ne arrivarono'),
        ('tuky-15-6.jpg', 'Per la prima volta pensai che forse'),
    ],
    'tuky-16': [
        ('tuky-16-1.jpg', 'Contattò una consulente indipendente'),
        ('tuky-16-2.jpg', 'Marta esaminò i file e i documenti.'),
        ('tuky-16-3.jpg', '«Le immagini non dimostrano che'),
        ('tuky-16-4.jpg', '«Quindi non avrò mai i numeri della'),
        ('tuky-16-5.jpg', 'La consulente ci consigliò di conservare'),
        ('tuky-16-6.jpg', 'Poi aggiunse una notizia: il giorno'),
    ],
    'tuky-17': [
        ('tuky-17-1.jpg', 'Ferri riuscì a ottenere un incontro'),
        ("tuky-17-2.jpg", "Giulia e io aspettammo fuori dall'edificio."),
        ('tuky-17-3.jpg', '«Rinaldi sostiene che i test siano'),
        ('tuky-17-4.jpg', 'Il sistema aveva selezionato un'),
        ('tuky-17-5.jpg', 'Mi aveva scelto perché mi spostavo'),
        ('tuky-17-6.jpg', 'Rinaldi aveva fissato una conferenza'),
    ],
    'tuky-18': [
        ('tuky-18-1.jpg', 'Il messaggio arrivò alle sei del'),
        ('tuky-18-2.jpg', 'Giulia propose di avvisare i servizi'),
        ('tuky-18-3.jpg', 'Inviammo la fotografia e tutte'),
        ('tuky-18-4.jpg', 'Un responsabile ci disse che avrebbero'),
        ('tuky-18-5.jpg', 'Più tardi sapemmo che un autobus'),
        ('tuky-18-6.jpg', 'Poco dopo arrivò una frase: «Evento'),
    ],
    'tuky-19': [
        ("tuky-19-1.jpg", "C'era un sistema di previsione,"),
        ("tuky-19-2.jpg", "A volte mostrava un'immagine, altre"),
        ('tuky-19-3.jpg', 'Sullo schermo non apparve un numero.'),
        ('tuky-19-4.jpg', '«Tuky, desideri conoscere il rischio'),
        ('tuky-19-5.jpg', '«Il sistema ti ha classificato'),
        ('tuky-19-6.jpg', '«Le regole sono definite dagli'),
    ],
    'tuky-20': [
        ('tuky-20-1.jpg', 'Con la registrazione, i documenti'),
        ('tuky-20-2.jpg', 'NORA generava scenari di rischio.'),
        ('tuky-20-3.jpg', 'Il numero inesistente non era magia:'),
        ('tuky-20-4.jpg', 'Avevo visitato una fiera tecnologica'),
        ('tuky-20-5.jpg', 'Ferri ammise di averla preparata,'),
        ('tuky-20-6.jpg', '«La prossima volta», dissi, «provate'),
    ],
    'tuky-21': [
        ('tuky-21-1.jpg', 'Due giorni prima della conferenza'),
        ("tuky-21-2.jpg", "Mostrava l'ingresso del centro"),
        ("tuky-21-3.jpg", "Ero davanti all'edificio, con lo"),
        ('tuky-21-4.jpg', '«Allora dobbiamo fare tutto quello'),
        ('tuky-21-5.jpg', 'Avvisammo le autorità e gli organizzatori,'),
        ('tuky-21-6.jpg', 'La sera guardai ancora la fotografia.'),
    ],
    'tuky-22': [
        ('tuky-22-1.jpg', 'Io, Giulia e Marta arrivammo vicino'),
        ('tuky-22-2.jpg', 'La dimostrazione con il pubblico'),
        ('tuky-22-3.jpg', 'Rinaldi protestò davanti ai giornalisti,'),
        ('tuky-22-4.jpg', 'Mostravano indicazioni contraddittorie'),
        ('tuky-22-5.jpg', 'Vidi soltanto una porta aperta,'),
        ('tuky-22-6.jpg', 'Apparve una sola frase: «Scenario'),
    ],
    'tuky-23': [
        ('tuky-23-1.jpg', 'Orizzonte annunciò una verifica'),
        ('tuky-23-2.jpg', 'Le autorità competenti iniziarono'),
        ('tuky-23-3.jpg', 'Ferri parlò con i giornalisti,'),
        ('tuky-23-4.jpg', 'Marta spiegò perché una previsione,'),
        ('tuky-23-5.jpg', 'Pensai alla bicicletta rossa, al'),
        ('tuky-23-6.jpg', '«Una cosa rivoluzionaria: mangerò'),
    ],
    'tuky-24': [
        ('tuky-24-1.jpg', 'Tornai a Torino alla fine di novembre.'),
        ('tuky-24-2.jpg', 'Ogni tanto ci incontravamo per'),
        ('tuky-24-3.jpg', 'Sullo schermo comparve una fotografia'),
        ('tuky-24-4.jpg', 'Subito dopo arrivò un testo: «Sono'),
        ('tuky-24-5.jpg', 'Il giorno dopo, alle 16:20, ero'),
        ('tuky-24-6.jpg', 'La previsione si avverò immediatamente.'),
    ],
    'tuky-25': [
        ('tuky-25-1.jpg', 'Arrivò la primavera del 2027.'),
        ('tuky-25-2.jpg', 'Voleva raccontare la nostra avventura'),
        ("tuky-25-3.jpg", "La sera dell'inaugurazione arrivarono"),
        ('tuky-25-4.jpg', 'Lui rimase a lungo davanti a una'),
        ('tuky-25-5.jpg', 'Giulia alzò il bicchiere.'),
        ('tuky-25-6.jpg', 'Solo un promemoria scritto da me:'),
    ],
}


def correr(*que):
    return subprocess.run(que, capture_output=True, text=True, check=True)


def pausas(mp3):
    """Las pausas del audio: [(desde, hasta)]."""
    salida = correr('ffmpeg', '-hide_banner', '-i', str(mp3), '-af',
                    'silencedetect=noise=-30dB:d=0.1', '-f', 'null', '-').stderr
    desde = [float(x) for x in re.findall(r'silence_start: (-?[\d.]+)', salida)]
    hasta = [float(x) for x in re.findall(r'silence_end: ([\d.]+)', salida)]
    return list(zip(desde, hasta))


def repartir(frases, empieza, termina, todas):
    """En qué segundo arranca cada frase de un fragmento."""
    if len(frases) == 1:
        return [empieza], 0.0
    # La pausa del final es la que separa del fragmento que sigue.
    adentro = [(a, b) for a, b in todas if a > empieza + 0.25 and b < termina - 0.2]
    if len(adentro) < len(frases) - 1:
        raise SystemExit(f'faltan pausas en {empieza}: {frases}')
    # El silencio que se solapa con el final no es voz.
    fin_de_voz = min([a for a, b in todas if a > empieza and b >= termina - 0.2]
                     or [termina])

    def voz(a, b):
        return (b - a) - sum(min(y, b) - max(x, a) for x, y in todas
                             if x < b and y > a)

    # Cada cifra cuenta por cinco letras: "11:17" se lee "undici e diciassette".
    largos = [len(re.sub(r'\d', 'xxxxx', re.sub(r'\W', '', f))) + 2
              for f in frases]
    ritmo = voz(empieza, fin_de_voz) / sum(largos)
    mejor = None
    for corte in itertools.combinations(adentro, len(frases) - 1):
        bordes = [empieza] + [b for _, b in corte] + [fin_de_voz]
        costo = 0.0
        for i, largo in enumerate(largos):
            esperado = largo * ritmo
            costo += (voz(bordes[i], bordes[i + 1]) - esperado) ** 2 / esperado
        # Entre frases se respira más que en una coma.
        costo -= sum(min(b - a, 0.7) for a, b in corte) * 0.8
        if mejor is None or costo < mejor[0]:
            mejor = (costo, bordes[:-1])
    arranques = [empieza] + [round(b - 0.05, 2) for b in mejor[1][1:]]
    peor = max(abs(voz(a, b) / (l * ritmo) - 1) for a, b, l in zip(
        mejor[1], mejor[1][1:] + [fin_de_voz], largos))
    return arranques, peor


def proporcion(dibujos, dibujo):
    ancho, alto = correr('ffprobe', '-v', 'error', '-show_entries',
                         'stream=width,height', '-of', 'csv=p=0',
                         str(dibujos / dibujo)).stdout.strip().split(',')
    return round(int(ancho) / int(alto), 3)


def capitulo(cuento, numero, carpeta, dibujos):
    mp3 = carpeta / f"{cuento['id']}.mp3"
    fragmentos = json.loads((carpeta / f"{cuento['id']}.json").read_text())['fragmentos']
    dura = float(correr('ffprobe', '-v', 'error', '-show_entries',
                        'format=duration', '-of', 'csv=p=0', str(mp3)).stdout)
    textos = [l['it'] for l in cuento['lineas']]
    assert [i for f in fragmentos for i in f['lineas']] == list(range(len(textos)))

    todas = pausas(mp3)
    arranques = []
    for f, sigue in zip(fragmentos[1:], fragmentos[2:] + [{'t': dura}]):
        frases = [textos[i] for i in f['lineas']]
        cuando, peor = repartir(frases, f['t'], sigue['t'], todas)
        if peor > 0.45:
            print(f"  mirar {cuento['id']} {cuando} {peor:.2f}: {frases}")
        arranques += cuando

    # El español viaja con cada renglón. Antes el catálogo llevaba sólo el
    # italiano, así que escuchando no había forma de entender lo que decía:
    # la única ayuda era tocar una palabra, y eso se sacó. Sale de la misma
    # línea de racconti.json, así que no hay una traducción nueva que
    # mantener; es la de siempre, copiada.
    renglones = [
        {'t': linea['it'], 'es': linea.get('es', ''), 'desde': a, 'hasta': b}
        for linea, a, b in zip(cuento['lineas'], arranques,
                               arranques[1:] + [round(dura, 2)])
    ]
    for dibujo, empieza_con in DIBUJOS.get(cuento['id'], []):
        donde = [r for r in renglones if r['t'].startswith(empieza_con)]
        assert len(donde) == 1, (dibujo, empieza_con, len(donde))
        donde[0]['dibujo'] = dibujo
        donde[0]['proporcion'] = proporcion(dibujos, dibujo)

    titulo = re.sub(r'^Capitolo \d+ · ', '', cuento['titulo'])
    return {
        'id': cuento['id'].replace('-', '_'),
        'titulo': f'{numero}. {titulo}',
        'archivo': mp3.name,
        'segundos': round(dura),
        'bytes': mp3.stat().st_size,
        'tituloDesde': 0.0,
        'tituloHasta': arranques[0],
        'renglones': renglones,
    }


def main():
    cual = sys.argv[1]
    if cual not in NOVELAS:
        raise SystemExit(f'novelas: {", ".join(NOVELAS)}')
    quien = NOVELAS[cual]
    carpeta = Path(sys.argv[2])
    cuentos = json.loads((ASSETS / 'racconti.json').read_text())['racconti']
    novela = [c for c in cuentos if c.get('serie') == quien['serie']]
    if not novela:
        raise SystemExit(f"racconti.json no tiene la serie {quien['serie']}")
    datos = {
        'version': 1,
        'base': f"{RAMAS}/{quien['rama']}",
        'titulo': quien['titulo'],
        'credito': quien['credito'],
        'deQuien': quien['titulo'],
        'capitulos': [capitulo(c, n, carpeta, ASSETS / quien['dibujos'])
                      for n, c in enumerate(novela, 1)],
    }
    (ASSETS / quien['salida']).write_text(
        json.dumps(datos, ensure_ascii=False, indent=1) + '\n')
    print(quien['salida'] + ':', len(datos['capitulos']), 'capítulos,',
          sum(len(c['renglones']) for c in datos['capitulos']), 'frases')


if __name__ == '__main__':
    main()
