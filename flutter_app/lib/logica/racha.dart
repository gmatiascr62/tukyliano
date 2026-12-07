import '../datos/progreso.dart';
import '../modelos/percorso.dart';

/// Lo que va en la barra de abajo del mapa: cómo venís y qué sigue.
///
/// Acá estuvieron las luces, y antes de las luces estuvo la semana
/// dibujada. Se vuelve a la semana a pedido de Matías, así que conviene
/// dejar escrito el argumento con el que había perdido, porque sigue
/// siendo cierto: **la semana cuenta días y las luces contaban lecciones**,
/// y lo que hace avanzar es la lección. Se puede sostener una racha
/// entrando a practicar dos minutos sin terminar nada.
///
/// Se eligió igual la racha, y no por olvido: es la cuenta que se entiende
/// sin que nadie la explique, y el renglón de abajo sigue nombrando la
/// lección que toca, así que lo que hace avanzar no desaparece de la
/// pantalla. Lo que se fue del todo es el castigo: ya no se pierde nada
/// por no venir.

/// Una lección para hacer ahora: la ciudad donde está parado el alumno y
/// el título de la que le toca.
typedef Siguiente = ({String ciudad, String leccion});

/// La lección que sigue, o null si no hay ninguna.
///
/// Se recorre el camino en orden y se devuelve la primera sin hacer de la
/// primera ciudad que no esté terminada, que es exactamente la regla con
/// la que el mapa decide qué ciudad está abierta. Si se llega a una
/// ciudad sin lecciones se corta ahí: de esa no se pasa, así que ofrecer
/// algo de más adelante sería mandar al alumno a una puerta cerrada.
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

/// Lo que dice el cartelito debajo del número de la racha.
///
/// En cero no dice "0 días", que es una forma de retar: dice qué hacer
/// hoy, que es lo único que cambia el número.
String comoVaLaRacha(int racha) => switch (racha) {
  0 => 'Arrancá hoy',
  1 => 'día practicando',
  _ => 'días seguidos',
};

/// El renglón de abajo de todo: no dice cómo venís, dice **qué hacer**.
///
/// Es lo único en la pantalla que nombra la lección que toca, así que
/// sobrevivió a las dos versiones anteriores de la barra sin cambiar.
String queHacerAhora({Siguiente? sigue}) => sigue == null
    ? 'Terminaste todo lo que hay por ahora'
    : 'Seguís en ${sigue.ciudad} · ${sigue.leccion}';
