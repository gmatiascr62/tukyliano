/// Las estrellas que lleva cada ciudad en el mapa.
///
/// Lo pidió Matías: tres si la hiciste perfecta, una o dos según los
/// errores. El criterio exacto lo dejó a mi criterio, y es éste.
library;

import '../datos/progreso.dart';
import '../modelos/percorso.dart';

/// Cuántas estrellas puede tener una ciudad.
const int cuantasEstrellas = 3;

/// Las estrellas de una lección, por los errores que costó.
///
/// Se cuentan errores y no porcentaje a propósito: es lo que dijo Matías
/// —"según los errores que tuviste"— y además es lo que el alumno puede
/// contar de memoria mientras la hace. Un 87% no lo siente nadie; dos
/// errores sí.
int estrellasDeLaLeccion(int errores) => switch (errores) {
  0 => 3,
  1 || 2 => 2,
  _ => 1,
};

/// Las estrellas de la ciudad, o null si no corresponde mostrar ninguna.
///
/// Devuelve null en dos casos distintos que se ven igual en la pantalla
/// —sin estrellas— pero que no son lo mismo:
///
///  - La ciudad no está terminada. Las estrellas aparecen al completarla,
///    junto con la bandera. Mostrarlas antes sería un número que sube y
///    baja con cada lección, y eso se lee como que lo están puntuando a
///    uno mal.
///  - Está terminada pero falta la nota de alguna lección. Son las que se
///    hicieron antes de que la app guardara esto. No se inventa un
///    puntaje: se muestra la bandera sin estrellas hasta que se rehagan.
///
/// Es el promedio de las lecciones, **redondeado para abajo**: tres
/// estrellas en una ciudad quiere decir que no hubo un solo error en
/// ninguna de sus lecciones.
int? estrellasDeLaCiudad(Ciudad ciudad, Progreso progreso) {
  if (ciudad.lecciones.isEmpty) return null;

  var suma = 0;
  for (final leccion in ciudad.lecciones) {
    if (!progreso.hizo(leccion.id)) return null;
    final errores = progreso.erroresDe(leccion.id);
    if (errores == null) return null;
    suma += estrellasDeLaLeccion(errores);
  }
  return suma ~/ ciudad.lecciones.length;
}
