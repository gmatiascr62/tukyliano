# Cómo se traducen Pinocchio y las fábulas

Eran las dos únicas colecciones de Escuchar sin castellano: 3.544 renglones.
Las dos novelas lo tienen porque el texto salió de `racconti.json`, que vino
traducido de entrada; estas dos salieron de Wikisource, en italiano y nada
más.

**Las 22 fábulas ya están.** Las tradujo ChatGPT renglón por renglón y están
en `favole.json`. Lo que queda es Pinocchio: 36 capítulos, 2.882 renglones.

## Dónde están

Acá mismo, en `scripts/por_traducir/` del repositorio, al lado de este
archivo. En el teléfono se abren desde GitHub y se copia el contenido derecho
al chat:

https://github.com/gmatiascr62/tukyliano/tree/main/scripts/por_traducir

Es un capítulo por archivo, con los renglones numerados:

- `pinocchio-01.txt` … `pinocchio-36.txt` — 2.882 renglones

El número del archivo es el del capítulo: `pinocchio-07.txt` es el capítulo 7.
Lo que ya está traducido no queda acá: los archivos de las fábulas se
borraron al meterlas en el catálogo, así que lo que se ve en esta carpeta es
exactamente lo que falta.

Se pueden hacer de a uno y en cualquier orden. No hace falta terminarlos todos
para que sirvan: cada capítulo traducido se puede poner solo.

Los arma `scripts/armar_para_traducir.py` a partir de los catálogos, por si
alguno cambia y hay que rehacerlos.

## Qué pedirle a ChatGPT

Pegar esto, y abajo el contenido del archivo:

> Traducí al castellano este capítulo, renglón por renglón.
>
> Reglas:
>
> - Una línea de salida por cada línea de entrada, con el mismo número.
>   Ni una de más ni una de menos, aunque la frase quede partida al medio:
>   el castellano se muestra debajo del italiano mientras se escucha el
>   audio, así que los renglones tienen que coincidir.
> - Castellano neutro latinoamericano, informal, el de alguien contando un
>   cuento. No España.
> - Los nombres propios no se traducen: Pinocchio, Geppetto, Ciliegia.
> - Si un renglón es un pedazo de oración, se traduce ese pedazo, sin
>   completarlo con lo que viene después.
> - Sólo las líneas numeradas, sin encabezado, sin comentarios y sin
>   explicar nada.

## Qué devolver

El texto que conteste, tal cual, así:

```
1. Había una vez...  ¡Un rey!
2. dirán enseguida mis pequeños lectores.
3. No, chicos, se equivocaron.
```

Se puede pegar en el chat o guardarlo como archivo. Lo que importa es que
estén todos los números y que sean los mismos que en el archivo de entrada.
Un renglón de menos corre todos los que siguen, y el texto quedaría diciendo
una cosa mientras la voz dice otra.

## Qué pasa después

Los archivos que vuelven se dejan en `scripts/traducidos/`, con el mismo
nombre que los de acá, y los mete en el catálogo:

    python3 scripts/poner_traduccion.py pinocchio

Compara número por número contra el catálogo antes de escribir y, si falta
uno, sobra uno o quedó vacío, no escribe nada y dice cuál. Los capítulos que
todavía no estén se saltean, así que se puede correr con tres hechos y volver
a correrlo cuando haya diez.

Una vez puestos, los `.txt` —el de acá y el traducido— se borran: el catálogo
pasa a ser el único lugar donde vive esa traducción, y así no hay dos copias
que puedan decir cosas distintas.
