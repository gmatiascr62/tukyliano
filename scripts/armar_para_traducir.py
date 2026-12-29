"""Arma los archivos que se le pasan a ChatGPT para traducir.

Pinocchio y las fábulas son las dos únicas colecciones de Escuchar sin
castellano: tres mil quinientos renglones. Las novelas lo tienen porque
el texto sale de racconti.json, que vino traducido de entrada; estas dos
salieron de Wikisource, en italiano y nada más.

Se parte en un archivo por capítulo (o por fábula) y con los renglones
numerados a propósito. Numerados porque lo que de verdad importa no es
que la traducción sea linda sino que haya exactamente una por renglón y
en el mismo orden: el castellano se muestra **debajo** del italiano
mientras suena, así que un renglón de menos corre todos los que siguen y
el texto queda diciendo una cosa mientras la voz dice otra. Con los
números eso se puede verificar en vez de confiar.

    python3 scripts/armar_para_traducir.py
"""
import json
import pathlib

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ASSETS = RAIZ / 'flutter_app' / 'assets'
SALIDA = pathlib.Path(__file__).resolve().parent / 'por_traducir'

# archivo del catálogo -> clave de la lista adentro, prefijo de los archivos.
COLECCIONES = {
    'pinocchio.json': ('capitulos', 'pinocchio'),
    'favole.json': ('favole', 'favole'),
}


def main():
    SALIDA.mkdir(exist_ok=True)
    for archivo, (clave, prefijo) in COLECCIONES.items():
        datos = json.loads((ASSETS / archivo).read_text())
        for numero, uno in enumerate(datos[clave], start=1):
            renglones = uno['renglones']
            texto = [f"# {uno['titulo']}", '']
            texto += [f"{i}. {r['t']}" for i, r in enumerate(renglones, 1)]
            destino = SALIDA / f'{prefijo}-{numero:02d}.txt'
            destino.write_text('\n'.join(texto) + '\n')
            print(f'{destino.name}: {len(renglones)} renglones')


if __name__ == '__main__':
    main()
