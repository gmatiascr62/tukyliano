# Fotos del perrito que todavía no tienen ciudad

Las fotos del álbum del viaje viven en `flutter_app/assets/album/`, y ahí
entran al APK. Esta carpeta es la sala de espera: **las fotos de ciudades
que todavía no tienen lecciones**.

Por qué no están allá directamente: el álbum abre una foto cada tantas
lecciones de su ciudad, repartidas entre las que haya. Una ciudad sin
lecciones no puede abrir ninguna, así que declararlas sería prometer algo
que no se puede cumplir —hay un test que no lo deja— y además las cinco
pesarían en el APK sin que nadie pueda verlas nunca.

## Cómo se mudan

Cuando la ciudad tenga sus lecciones:

1. Copiar los `.jpg` a `flutter_app/assets/album/`.
2. Agregar el `album` de esa ciudad en `flutter_app/assets/percorso.json`,
   con el `archivo` y el `texto` de cada una.
3. Borrarlas de acá.

Los tests de `flutter_app/test/album_test.dart` chequean lo demás: que el
archivo exista, que tenga pie de foto y que la última se pueda abrir
terminando la ciudad.

## Esperando: Firenze y Milano

Las diez que Matías mandó el 6/12/2026, antes de que esas dos ciudades
tengan lecciones. Las de Roma llegaron el mismo día y ya se mudaron al
álbum, porque Roma sí tiene sus diez.

Conservan el nombre con el que llegaron, que dice de qué es cada una:
`firenze-3-ponte-vecchio.jpg`. Al mudarlas se renombran a `firenze-3.jpg`
y recién ahí se les escribe el pie de foto, mirando cada una. No los
escribo ahora a propósito: un pie puesto de memoria sobre el nombre del
archivo es exactamente el tipo de error que ningún test encuentra.

### Cuatro de Milano llegaron chicas

| Archivo | Tamaño |
|---|---|
| `milano-1-duomo.jpg` | 1100×1100, como las otras veinte |
| `milano-2-galleria.jpg` | **307×514** |
| `milano-3-san-siro.jpg` | **308×514** |
| `milano-4-compras.jpg` | **307×514** |
| `milano-5-bosco-verticale.jpg` | **307×514** |

En el álbum, cada tarjeta ocupa media pantalla: en un celular moderno
son unos 570 píxeles de ancho. Una foto de 307 se ve blanda ahí, y
agrandarla no arregla nada —no hay detalle que recuperar, sólo se
inventa—. Por eso se guardan tal cual llegaron, sin tocarlas.

Si Matías las vuelve a generar al tamaño de las demás, se reemplazan y
listo. Si no, entran igual: se van a ver más blandas que el resto del
álbum, nada más.

Las de Napoli se mudaron el 1/12/2026 y las de Roma el 6/12/2026, las
dos veces cuando la ciudad tuvo sus diez lecciones.
