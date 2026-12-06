// Las seis luces del mapa: cómo se ganan, cómo se apagan, y sobre todo
// qué es lo que no se puede tocar.
//
// Antes esta era la parte de la app que **sacaba** cosas: una luz por
// semana y, con la fila apagada, la prueba de una ciudad. Eso se sacó.
// Lo que se mide acá ahora es la promesa al revés: pasen las semanas que
// pasen, lo que el alumno hizo sigue hecho. Un error en esta dirección
// es el más caro de todos, porque le borraría a alguien algo que ganó de
// verdad, así que se mide con el reloj puesto a mano y no mirando la
// pantalla.

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/logica/luces.dart';
import 'package:tukyliano/modelos/percorso.dart';

Progreso _nuevo() => Progreso(carpeta: () async => null);

Ciudad _ciudad(String id) => Ciudad(
  id: id,
  nombre: id,
  lecciones: [
    for (var i = 1; i <= 10; i++) Leccion(id: '$id-$i', titulo: 'Lección $i'),
    Leccion(id: '$id-prueba', titulo: 'La prueba', esPrueba: true),
  ],
);

final _camino = [_ciudad('olbia'), _ciudad('cagliari'), _ciudad('palermo')];

/// Hace [cuantas] lecciones distintas, que es lo que suma luz.
void _hacer(Progreso progreso, int cuantas, {String ciudad = 'olbia'}) {
  for (var i = 1; i <= cuantas; i++) {
    progreso.termino('$ciudad-$i');
  }
}

void main() {
  group('ganar luces', () {
    test('cada dos lecciones se prende una', () {
      final progreso = _nuevo();
      expect(progreso.luces, 0);

      progreso.termino('olbia-1');
      expect(progreso.luces, 0, reason: 'con una sola todavía no');
      progreso.termino('olbia-2');
      expect(progreso.luces, 1);
      progreso.termino('olbia-3');
      progreso.termino('olbia-4');
      expect(progreso.luces, 2);
    });

    test('seis es el tope: lo que sobra se pierde', () {
      final progreso = _nuevo();
      _hacer(progreso, 10);
      expect(progreso.luces, 5, reason: 'diez lecciones son cinco luces');

      _hacer(progreso, 10, ciudad: 'cagliari');
      expect(progreso.luces, cuantasLuces, reason: 'no pasa de seis');
    });

    test('la misma lección dos veces seguidas no suma', () {
      // Si no, se juntarían las seis luces repitiendo la lección 1.
      final progreso = _nuevo();
      for (var i = 0; i < 10; i++) {
        progreso.termino('olbia-1');
      }

      expect(progreso.luces, 0);
    });

    test('alternando dos lecciones sí suma: repasar es estudiar', () {
      // El que terminó todo el contenido no tiene lecciones nuevas, y
      // tiene que poder mantener las luces repasando.
      final progreso = _nuevo();
      progreso.termino('olbia-1');
      progreso.termino('olbia-2');
      progreso.termino('olbia-1');
      progreso.termino('olbia-2');

      expect(progreso.luces, 2);
    });

    test('la prueba cuenta como una lección más', () {
      final progreso = _nuevo();
      progreso.termino('olbia-10');
      progreso.termino('olbia-prueba');

      expect(progreso.luces, 1);
    });
  });

  group('perder luces', () {
    test('una semana entera sin estudiar apaga una', () {
      final progreso = _nuevo();
      _hacer(progreso, 6); // tres luces
      expect(progreso.luces, 3);

      final enSeisDias = DateTime.now().add(const Duration(days: 6));
      cobrarElOlvido(progreso, hoy: enSeisDias);
      expect(progreso.luces, 3, reason: 'seis días no es una semana');

      final enSieteDias = DateTime.now().add(const Duration(days: 7));
      cobrarElOlvido(progreso, hoy: enSieteDias);
      expect(progreso.luces, 2);
    });

    test('tres semanas de una sola vez apagan tres', () {
      // El que vuelve después de un mes tiene que encontrar la cuenta
      // hecha, no una sola semana cobrada por abrir la app una vez.
      final progreso = _nuevo();
      _hacer(progreso, 10);
      _hacer(progreso, 2, ciudad: 'cagliari');
      expect(progreso.luces, cuantasLuces);

      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 21)),
      );
      expect(progreso.luces, cuantasLuces - 3);
    });

    test('el mismo castigo no se cobra dos veces', () {
      // Sin esto, abrir la app tres veces el mismo día cobraría tres
      // semanas.
      final progreso = _nuevo();
      _hacer(progreso, 6);
      final dentroDeDosSemanas = DateTime.now().add(const Duration(days: 14));

      cobrarElOlvido(progreso, hoy: dentroDeDosSemanas);
      expect(progreso.luces, 1);
      cobrarElOlvido(progreso, hoy: dentroDeDosSemanas);
      cobrarElOlvido(progreso, hoy: dentroDeDosSemanas);
      expect(progreso.luces, 1, reason: 'ya estaba cobrado');
    });

    test('hacer una lección reinicia el reloj', () {
      final progreso = _nuevo();
      _hacer(progreso, 6);
      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 7)),
      );
      expect(progreso.luces, 2);

      // Vuelve a estudiar: desde acá empieza a contar de nuevo.
      progreso.termino('olbia-7');
      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 6)),
      );
      expect(progreso.luces, 2, reason: 'no pasó una semana desde la última');
    });

    test('sin ninguna lección hecha no se castiga nada', () {
      // El que instaló la app y no entró en un mes no perdió nada: no
      // había empezado.
      final progreso = _nuevo();

      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 60)),
      );
      expect(progreso.luces, 0);
      expect(progreso.hizo('olbia-prueba'), isFalse);
    });
  });

  group('lo ganado no se toca', () {
    // El reemplazo del castigo viejo. Antes, con la fila apagada, cada
    // semana deshacía la prueba de la última ciudad aprobada. Estos tests
    // son los que no dejan que vuelva por la ventana.
    test('un año sin entrar apaga la fila y no saca nada más', () {
      final progreso = _nuevo();
      _hacer(progreso, 10);
      progreso.termino('olbia-prueba');
      final loQueHizo = {
        for (var i = 1; i <= 10; i++) 'olbia-$i',
        'olbia-prueba',
      };

      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 365)),
      );

      expect(progreso.luces, 0, reason: 'la fila sí se apaga entera');
      for (final leccion in loQueHizo) {
        expect(
          progreso.hizo(leccion),
          isTrue,
          reason: '$leccion se hizo de verdad y tiene que seguir hecha',
        );
      }
    });

    test('la prueba aprobada sigue aprobada, que es lo que abre la ciudad '
        'siguiente y el racconto', () {
      // Lo que más molestaba del castigo viejo no era la ciudad: era
      // volver y encontrar cerrado un cuento que ya habías leído. Las dos
      // cosas se calculan de la prueba, así que alcanza con que la prueba
      // no se pueda deshacer.
      final progreso = _nuevo()
        ..termino('olbia-prueba')
        ..termino('cagliari-prueba');

      cobrarElOlvido(
        progreso,
        hoy: DateTime.now().add(const Duration(days: 7 * 20)),
      );

      expect(progreso.hizo('olbia-prueba'), isTrue);
      expect(progreso.hizo('cagliari-prueba'), isTrue);
    });

    test('cobrar el olvido muchas veces seguidas tampoco saca nada', () {
      // Cada arranque de la app lo llama. Veinte arranques no pueden
      // hacer lo que uno no hace.
      final progreso = _nuevo();
      _hacer(progreso, 4);
      progreso.termino('olbia-prueba');

      for (var vez = 0; vez < 20; vez++) {
        cobrarElOlvido(
          progreso,
          hoy: DateTime.now().add(Duration(days: 30 * (vez + 1))),
        );
      }

      expect(progreso.luces, 0);
      expect(progreso.hizo('olbia-prueba'), isTrue);
      expect(progreso.hizo('olbia-4'), isTrue);
    });
  });

  group('la lección que sigue', () {
    test('es la primera sin hacer de la ciudad donde está parado', () {
      final progreso = _nuevo();
      expect(loQueSigue(_camino, progreso), (
        ciudad: 'olbia',
        leccion: 'Lección 1',
      ));

      _hacer(progreso, 3);
      expect(loQueSigue(_camino, progreso), (
        ciudad: 'olbia',
        leccion: 'Lección 4',
      ));
    });

    test('terminada una ciudad, pasa a la que viene', () {
      final progreso = _nuevo();
      _hacer(progreso, 10);
      progreso.termino('olbia-prueba');

      expect(loQueSigue(_camino, progreso), (
        ciudad: 'cagliari',
        leccion: 'Lección 1',
      ));
    });

    test('la prueba también es una lección para ofrecer', () {
      final progreso = _nuevo();
      _hacer(progreso, 10);

      expect(loQueSigue(_camino, progreso), (
        ciudad: 'olbia',
        leccion: 'La prueba',
      ));
    });

    test('con todo el camino hecho no hay ninguna', () {
      final progreso = _nuevo();
      for (final ciudad in _camino) {
        _hacer(progreso, 10, ciudad: ciudad.id);
        progreso.termino('${ciudad.id}-prueba');
      }

      expect(loQueSigue(_camino, progreso), isNull);
    });

    test('una ciudad sin contenido corta el camino, no se saltea', () {
      // Roma, Firenze y Milano están en el mapa con cero lecciones. De
      // Roma no se pasa, así que ofrecer algo de Firenze mandaría al
      // alumno a una ciudad que el mapa le muestra cerrada.
      const roma = Ciudad(id: 'roma', nombre: 'roma', lecciones: []);
      final camino = [_ciudad('olbia'), roma, _ciudad('firenze')];
      final progreso = _nuevo();
      _hacer(progreso, 10);
      progreso.termino('olbia-prueba');

      expect(loQueSigue(camino, progreso), isNull);
    });
  });

  group('el color y la palabra', () {
    test('las dos primeras son rojas, las dos del medio amarillas, las dos '
        'últimas verdes', () {
      expect(
        [for (var i = 0; i < cuantasLuces; i++) animoDeLaLuz(i)],
        [
          Animo.cuidado,
          Animo.cuidado,
          Animo.seguilo,
          Animo.seguilo,
          Animo.bien,
          Animo.bien,
        ],
      );
    });

    test('el color es el de la última luz prendida', () {
      expect(animoDe(0), Animo.cuidado);
      expect(animoDe(2), Animo.cuidado);
      expect(animoDe(3), Animo.seguilo);
      expect(animoDe(4), Animo.seguilo);
      expect(animoDe(5), Animo.bien);
      expect(animoDe(6), Animo.bien);
    });

    test('en verde el renglón nombra la lección que toca', () {
      const sigue = (ciudad: 'Napoli', leccion: 'Al telefono');

      expect(
        queHacerAhora(luces: 5, faltanParaLaLuz: 2, sigue: sigue),
        'Seguís en Napoli · Al telefono',
      );
      expect(
        queHacerAhora(luces: 6, faltanParaLaLuz: 1, sigue: sigue),
        'Seguís en Napoli · Al telefono',
      );
    });

    test('en rojo y amarillo dice cuánto falta para la próxima luz', () {
      // Es lo único que el mapa no puede mostrar solo, y es una cuenta
      // corta: una o dos lecciones.
      expect(
        queHacerAhora(luces: 1, faltanParaLaLuz: 1),
        'Una lección y prendés otra luz',
      );
      expect(
        queHacerAhora(luces: 2, faltanParaLaLuz: 2),
        'Dos lecciones y prendés otra luz',
      );
      expect(
        queHacerAhora(luces: 4, faltanParaLaLuz: 2),
        'Dos lecciones y prendés otra luz',
      );
    });

    test('en cero invita a volver, no reta', () {
      expect(
        queHacerAhora(luces: 0, faltanParaLaLuz: 2),
        'Volvé con una lección y arrancás de nuevo',
      );
    });

    test('nunca dice que estés por perder algo', () {
      // El renglón viejo decía "Estás por perder Cagliari". Desde que no
      // se pierde nada, decirlo sería mentira.
      const sigue = (ciudad: 'Napoli', leccion: 'Al telefono');
      for (var luces = 0; luces <= cuantasLuces; luces++) {
        for (var faltan = 1; faltan <= leccionesPorLuz; faltan++) {
          for (final cual in [sigue, null]) {
            final dicho = queHacerAhora(
              luces: luces,
              faltanParaLaLuz: faltan,
              sigue: cual,
            ).toLowerCase();
            expect(dicho, isNot(contains('perder')));
            expect(dicho, isNot(contains('a salvo')));
          }
        }
      }
    });

    test('con el contenido terminado no promete una lección que no hay', () {
      expect(
        queHacerAhora(luces: 6, faltanParaLaLuz: 2),
        'Terminaste todo lo que hay por ahora',
      );
    });
  });
}
