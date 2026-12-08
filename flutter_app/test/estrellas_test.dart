import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/logica/estrellas.dart';
import 'package:tukyliano/modelos/percorso.dart';

/// Las estrellas de cada ciudad.
///
/// El criterio lo dejó Matías a mi criterio —"si lo pasás con errores
/// tenés una o dos estrellas según los errores que tuviste, eso tenés que
/// calcularlo vos"—, así que lo que estos tests fijan es una decisión y
/// no una regla heredada. Si cambia de opinión, se cambian acá primero.
void main() {
  group('por lección', () {
    test('sin errores, tres', () {
      expect(estrellasDeLaLeccion(0), 3);
    });

    test('uno o dos errores, dos', () {
      expect(estrellasDeLaLeccion(1), 2);
      expect(estrellasDeLaLeccion(2), 2);
    });

    test('de tres errores para arriba, una', () {
      expect(estrellasDeLaLeccion(3), 1);
      expect(estrellasDeLaLeccion(40), 1);
    });

    test('nunca menos de una ni más de tres', () {
      for (var errores = 0; errores < 100; errores++) {
        final cuantas = estrellasDeLaLeccion(errores);
        expect(cuantas, inInclusiveRange(1, cuantasEstrellas));
      }
    });
  });

  group('por ciudad', () {
    test('todo perfecto, tres', () {
      final progreso = _hechas({'a': 0, 'b': 0, 'c': 0});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 3);
    });

    test('un error en una sola lección ya baja la ciudad a dos', () {
      // Es duro a propósito: tres estrellas tiene que querer decir que no
      // hubo un solo error en toda la ciudad, o no significan nada.
      final progreso = _hechas({'a': 0, 'b': 1, 'c': 0});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 2);
    });

    test('se redondea para abajo, no para arriba', () {
      // Dos lecciones perfectas y una floja dan 3+3+1 = 7 sobre 3, que es
      // 2,33. Son dos, no tres.
      final progreso = _hechas({'a': 0, 'b': 0, 'c': 5});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 2);
    });

    test('todo mal, una', () {
      final progreso = _hechas({'a': 9, 'b': 9, 'c': 9});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 1);
    });
  });

  group('cuándo NO hay estrellas', () {
    test('la ciudad sin terminar no muestra ninguna', () {
      // Mostrarlas antes sería un número que sube y baja con cada
      // lección, y eso se lee como que lo están puntuando a uno mal.
      final progreso = _hechas({'a': 0, 'b': 0});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), isNull);
    });

    test('terminada pero sin nota guardada tampoco', () {
      // El caso de los diez que ya tienen la app: las lecciones están
      // hechas pero la nota nunca se guardó. Lo decidió Matías sabiendo
      // el costo, porque la alternativa era inventar un puntaje.
      final progreso = Progreso(carpeta: () async => null)
        ..termino('a', errores: 0)
        ..termino('b')
        ..termino('c', errores: 0);
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), isNull);
    });

    test('una ciudad sin lecciones tampoco', () {
      // Roma, Firenze y Milano estuvieron así mucho tiempo. Sin esto
      // darían tres estrellas por no tener nada que hacer.
      final progreso = Progreso(carpeta: () async => null);
      expect(estrellasDeLaCiudad(_ciudad(const []), progreso), isNull);
    });
  });

  group('rehacer una lección', () {
    test('queda la mejor nota, nunca la peor', () {
      // Sin esto las estrellas serían una trampa: practicar de nuevo
      // podría bajarlas, y eso empuja justo a no practicar.
      final progreso = Progreso(carpeta: () async => null)
        ..termino('a', errores: 0)
        ..termino('a', errores: 7);
      expect(progreso.erroresDe('a'), 0);
    });

    test('y mejorar sí la sube', () {
      final progreso = Progreso(carpeta: () async => null)
        ..termino('a', errores: 7)
        ..termino('a', errores: 1);
      expect(progreso.erroresDe('a'), 1);
    });

    test('rehacerla mal no borra las estrellas ya ganadas', () {
      final progreso = _hechas({'a': 0, 'b': 0, 'c': 0});
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 3);
      progreso.termino('b', errores: 9);
      expect(estrellasDeLaCiudad(_ciudad(['a', 'b', 'c']), progreso), 3);
    });
  });
}

Progreso _hechas(Map<String, int> errores) {
  final progreso = Progreso(carpeta: () async => null);
  errores.forEach((cual, cuantos) => progreso.termino(cual, errores: cuantos));
  return progreso;
}

Ciudad _ciudad(List<String> lecciones) => Ciudad(
  id: 'olbia',
  nombre: 'Olbia',
  lecciones: [
    for (final cual in lecciones) Leccion(id: cual, titulo: cual),
  ],
);
