import 'package:flutter/material.dart';

import '../datos/progreso.dart';
import '../modelos/percorso.dart';
import '../tema.dart';

/// En qué color está el camino, según cuántas luces quedan prendidas.
///
/// Las seis luces son dos rojas, dos amarillas y dos verdes, en ese orden,
/// así que el color es el de la última que se prendió. Con ninguna
/// prendida el color es el rojo igual: estar en cero no es estar bien.
enum Animo {
  cuidado(Tema.incorrecto),
  seguilo(Color(0xFFE0A526)),
  bien(Tema.verde);

  const Animo(this.color);

  final Color color;
}

/// El color de la luz número [cual], contando desde cero. Es fijo: las dos
/// primeras son rojas pase lo que pase, y por eso la fila entera se lee
/// como un termómetro aunque esté apagada.
Animo animoDeLaLuz(int cual) => switch (cual) {
  0 || 1 => Animo.cuidado,
  2 || 3 => Animo.seguilo,
  _ => Animo.bien,
};

/// En qué ánimo está el que lleva [luces] prendidas.
Animo animoDe(int luces) =>
    luces <= 0 ? Animo.cuidado : animoDeLaLuz(luces - 1);

/// Una lección para hacer ahora: la ciudad donde está parado el alumno y
/// el título de la que le toca.
typedef Siguiente = ({String ciudad, String leccion});

/// La lección que sigue, o null si no hay ninguna.
///
/// Se recorre el camino en orden y se devuelve la primera sin hacer de la
/// primera ciudad que no esté terminada, que es exactamente la regla con
/// la que el mapa decide qué ciudad está abierta. Si se llega a una
/// ciudad sin lecciones —Roma, Firenze y Milano, que todavía no tienen
/// contenido— se corta ahí: de esa no se pasa, así que ofrecer algo de
/// más adelante sería mandar al alumno a una puerta cerrada.
Siguiente? loQueSigue(List<Ciudad> ciudades, Progreso progreso) {
  for (final ciudad in ciudades) {
    if (ciudad.lecciones.isEmpty) return null;
    for (final leccion in ciudad.lecciones) {
      if (!progreso.hizo(leccion.id)) {
        return (ciudad: ciudad.nombre, leccion: leccion.titulo);
      }
    }
  }
  return null;
}

/// Cómo se escribe un número chico. Más arriba no llega: el renglón sólo
/// cuenta lo que falta para la próxima luz, y eso son dos lecciones.
const Map<int, String> _enPalabras = {1: 'Una', 2: 'Dos', 3: 'Tres'};

/// El renglón de abajo del mapa: no dice cómo venís, dice **qué hacer**.
///
/// "Vas firme" era un elogio con el que no se puede hacer nada. Esto
/// termina siempre en algo que se puede hacer hoy: con la fila llena, el
/// nombre de la lección que toca; con la fila a medias, cuánto falta para
/// prender la que sigue; en cero, la invitación a volver.
///
/// Lo que no dice nunca es que estés por perder algo, porque desde que se
/// sacó el castigo no hay nada que perder: lo ganado queda ganado.
String queHacerAhora({
  required int luces,
  required int faltanParaLaLuz,
  Siguiente? sigue,
}) {
  if (luces <= 0) return 'Volvé con una lección y arrancás de nuevo';
  if (animoDe(luces) == Animo.bien) {
    return sigue == null
        ? 'Terminaste todo lo que hay por ahora'
        : 'Seguís en ${sigue.ciudad} · ${sigue.leccion}';
  }
  final cuantas = _enPalabras[faltanParaLaLuz] ?? '$faltanParaLaLuz';
  final lecciones = faltanParaLaLuz == 1 ? 'lección' : 'lecciones';
  return '$cuantas $lecciones y prendés otra luz';
}

/// Cobra las semanas sin estudiar: una luz por semana, y nada más.
///
/// Antes, con la fila ya apagada, cada semana además deshacía la prueba
/// de la última ciudad aprobada: se cerraba la ciudad siguiente y el
/// racconto que esa prueba había abierto se cerraba solo. Matías lo
/// sacó, y tiene razón. Una prueba aprobada es algo que pasó; volver
/// después de un mes no hace que no haya pasado, y lo que más molestaba
/// no era la ciudad sino encontrar cerrado un cuento que ya habías
/// leído.
///
/// Lo que sí baja es la fila, que no es un logro sino un pulso: se
/// apaga sola y se vuelve a prender estudiando. Nada de lo ganado se
/// toca, y por eso `Progreso` ya no tiene con qué deshacer una lección.
void cobrarElOlvido(Progreso progreso, {DateTime? hoy}) {
  final semanas = progreso.semanasSinEstudiar(hoy: hoy);
  if (semanas <= 0) return;

  for (var golpe = 0; golpe < semanas && progreso.luces > 0; golpe++) {
    progreso.perderUnaLuz();
  }
  // Se cobran todas, incluso las que no tuvieron qué apagar: si no, el
  // mismo castigo volvería a intentarse en cada arranque.
  progreso.cobrarSemanas(semanas);
}
