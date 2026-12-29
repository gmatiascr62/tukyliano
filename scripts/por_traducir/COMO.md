# Cómo se traducen Pinocchio y las fábulas

Son las dos únicas colecciones de Escuchar sin castellano: 3.544 renglones.
Las dos novelas lo tienen porque el texto salió de `racconti.json`, que vino
traducido de entrada. Pinocchio y las fábulas salieron de Wikisource, en
italiano y nada más.

Los archivos están partidos en un capítulo (o una fábula) por archivo, con los
renglones numerados:

- `pinocchio-01.txt` … `pinocchio-36.txt` — 2.882 renglones
- `favole-01.txt` … `favole-22.txt` — 662 renglones

Se pueden hacer de a uno y en cualquier orden. No hace falta terminarlos todos
para que sirvan: cada capítulo traducido se puede poner solo.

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
estén todos los números y que sean los mismos que en el archivo de entrada:
eso se verifica antes de meterlo en el catálogo. Un renglón de menos corre
todos los que siguen, y el texto quedaría diciendo una cosa mientras la voz
dice otra.
