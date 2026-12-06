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

## Esperando: Roma

Las cinco de Roma, que Matías mandó el 6/12/2026, antes de que la ciudad
tenga sus lecciones. Ya están al tamaño del álbum (1100×1100) y con el
nombre que van a llevar, así que mudarlas es copiarlas y agregar esto al
`album` de Roma en `percorso.json`:

| Archivo | Pie de foto |
|---|---|
| `roma-1.jpg` | Selfie en el Coliseo vestido de césar |
| `roma-2.jpg` | Carbonara en una trattoria frente al Coliseo |
| `roma-3.jpg` | Selfie en la Fontana di Trevi |
| `roma-4.jpg` | Selfie en la Plaza de San Pedro vestido de Papa |
| `roma-5.jpg` | Selfie en un callejón del Trastevere |

Los pies están acá y no sueltos en un chat porque son lo único de la
foto que no se puede recuperar mirándola: el orden y el nombre del
archivo se deducen, el pie no.

Las de Napoli se mudaron al álbum el 1/12/2026, cuando la ciudad tuvo
sus diez lecciones. Si llegan fotos de Firenze o Milano antes que su
contenido, van acá igual.
