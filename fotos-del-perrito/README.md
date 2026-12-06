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

## Ahora mismo no hay ninguna esperando

Las siete ciudades del camino tienen sus lecciones y sus cinco fotos, así
que no quedó ninguna foto sin ciudad. Las últimas en mudarse fueron las de
Firenze y Milano, el 6/12/2026, el mismo día que llegaron.

Esta carpeta se queda igual: el día que se agregue una ciudad nueva al
mapa, sus fotos van a llegar antes que su contenido y van a parar acá.

Una sola cosa para acordarse de ese día: cuatro de las de Milano llegaron
primero a 307×514, un sexto de lo que mide una tarjeta del álbum, y hubo
que pedirlas de nuevo. La respuesta no era agrandarlas: en una foto chica
no hay detalle que recuperar, sólo se inventa.
