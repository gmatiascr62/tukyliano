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

Las diez están a 1100×1100, el tamaño del álbum, listas para mudarse.

Cuatro de las de Milano habían llegado primero a 307×514 —un sexto de
lo que mide una tarjeta del álbum, que en un celular moderno son unos
570 píxeles de ancho—. Matías las volvió a generar el mismo día y las
cinco quedaron al tamaño bueno. Queda anotado porque es el único
problema que tuvo una tanda de fotos hasta ahora, y porque la respuesta
no era agrandarlas: en una foto chica no hay detalle que recuperar,
sólo se inventa.

Las de Napoli se mudaron el 1/12/2026 y las de Roma el 6/12/2026, las
dos veces cuando la ciudad tuvo sus diez lecciones.
