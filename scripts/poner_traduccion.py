"""Mete en el catálogo las traducciones de scripts/traducidos/.

La otra mitad de armar_para_traducir.py. Aquél saca los renglones del
catálogo numerados para pasárselos a ChatGPT; éste devuelve el castellano
a su lugar, al lado del italiano, como `es` de cada renglón.

Lo que de verdad hace este script es **no** meterlos cuando no cierran.
El castellano se muestra debajo del italiano mientras suena el audio, así
que un renglón de menos corre todos los que siguen y el texto queda
diciendo una cosa mientras la voz dice otra: un error que no da ningún
error y que sólo se nota escuchando el capítulo entero. Por eso se
compara número por número y, si falta uno, sobra uno o quedó vacío, no se
escribe nada.

Los capítulos que todavía no estén traducidos se saltean: se puede correr
con tres archivos hechos y volver a correrlo cuando haya diez.

Una vez puesto un capítulo, los dos .txt —el de por_traducir/ y el de
traducidos/— se borran a mano. El catálogo pasa a ser el único lugar
donde vive esa traducción: dos copias de lo mismo terminan diciendo
cosas distintas, y además así lo que queda en por_traducir/ es
exactamente lo que falta.

    python3 scripts/poner_traduccion.py favole
    python3 scripts/poner_traduccion.py pinocchio
    python3 scripts/poner_traduccion.py            # las dos
"""
import json
import pathlib
import re
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ASSETS = RAIZ / 'flutter_app' / 'assets'
TRADUCIDOS = pathlib.Path(__file__).resolve().parent / 'traducidos'

# colección -> archivo del catálogo, clave de la lista adentro.
COLECCIONES = {
    'pinocchio': ('pinocchio.json', 'capitulos'),
    'favole': ('favole.json', 'favole'),
}

# "12. Lo que dice el renglón". El punto y los espacios de después se comen.
RENGLON = re.compile(r'^(\d+)\.[ \t]*(.*)$')


def leer(ruta):
    """{número: castellano} de un archivo traducido.

    Se saltean los renglones en blanco y los que empiezan con # (el
    título, que va de encabezado y no es un renglón del cuento).
    """
    lineas = {}
    for cruda in ruta.read_text().splitlines():
        cruda = cruda.strip()
        if not cruda or cruda.startswith('#'):
            continue
        marca = RENGLON.match(cruda)
        if not marca:
            raise ValueError(f'{ruta.name}: renglón sin número: {cruda[:60]!r}')
        numero = int(marca[1])
        if numero in lineas:
            raise ValueError(f'{ruta.name}: el número {numero} está dos veces')
        lineas[numero] = marca[2].strip()
    return lineas


def revisar(ruta, lineas, cuantos):
    """Los motivos por los que esta tanda no se puede usar. Vacío si cierra."""
    faltan = [i for i in range(1, cuantos + 1) if i not in lineas]
    sobran = sorted(i for i in lineas if i > cuantos)
    vacios = sorted(i for i, texto in lineas.items() if not texto)
    quejas = []
    if faltan:
        quejas.append(f'faltan los renglones {faltan}')
    if sobran:
        quejas.append(f'sobran los renglones {sobran} (el capítulo tiene '
                      f'{cuantos})')
    if vacios:
        quejas.append(f'quedaron vacíos los renglones {vacios}')
    return [f'{ruta.name}: {q}' for q in quejas]


def poner(cual):
    archivo, clave = COLECCIONES[cual]
    ruta = ASSETS / archivo
    catalogo = json.loads(ruta.read_text())

    quejas = []
    cambios = []
    for numero, uno in enumerate(catalogo[clave], start=1):
        traducido = TRADUCIDOS / f'{cual}-{numero:02d}.txt'
        if not traducido.exists():
            continue
        renglones = uno['renglones']
        lineas = leer(traducido)
        malo = revisar(traducido, lineas, len(renglones))
        if malo:
            quejas += malo
            continue
        cambios.append((renglones, lineas, traducido.name))

    if quejas:
        for queja in quejas:
            print(queja, file=sys.stderr)
        raise SystemExit(f'{cual}: no se escribió nada')

    for renglones, lineas, nombre in cambios:
        for i, renglon in enumerate(renglones, start=1):
            renglon['es'] = lineas[i]
        # Mismo orden de claves en todos: t, es, y después lo demás.
        primero = ['t', 'es']
        for i, renglon in enumerate(renglones):
            renglones[i] = {
                **{k: renglon[k] for k in primero if k in renglon},
                **{k: v for k, v in renglon.items() if k not in primero},
            }
        print(f'{nombre}: {len(renglones)} renglones')

    ruta.write_text(json.dumps(catalogo, ensure_ascii=False, indent=2) + '\n')
    faltan = sum(1 for uno in catalogo[clave]
                 for r in uno['renglones'] if not r.get('es'))
    print(f'{archivo}: {len(cambios)} capítulos puestos, {faltan} renglones '
          f'siguen sin traducir')


def main():
    cuales = sys.argv[1:] or list(COLECCIONES)
    for cual in cuales:
        if cual not in COLECCIONES:
            raise SystemExit(f'no conozco «{cual}»: {", ".join(COLECCIONES)}')
        poner(cual)


if __name__ == '__main__':
    main()
