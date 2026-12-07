import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/logica/racha.dart';
import 'package:tukyliano/modelos/percorso.dart';

/// Reemplaza a `luces_test.dart`. Lo que se prueba acá es otra cosa: no
/// cuántas luces quedan prendidas sino cuántos días seguidos se viene
/// practicando, que es lo que mide la barra desde que Matías la partió
/// al medio.
void main() {
  group('la racha', () {
    test('el que nunca practicó no tiene racha', () {
      expect(_progreso().racha, 0);
    });

    test('practicar hoy la arranca en uno', () {
      final progreso = _progreso()..practico();
      expect(progreso.racha, 1);
    });

    test('practicar dos veces el mismo día no la sube', () {
      final progreso = _progreso()
        ..practico()
        ..practico()
        ..practico();
      expect(progreso.racha, 1);
    });

    test('días seguidos la suben', () async {
      // Se arma el archivo con los días ya puestos, que es la única forma
      // de probar el paso del tiempo sin esperar un día.
      final progreso = await _conDias([2, 1, 0]);
      expect(progreso.racha, 3);
    });

    test('un día salteado la corta: cuenta sólo lo seguido', () async {
      // Practicó hace 5, 4 y 3 días, faltó hace 2, y volvió ayer y hoy.
      // La racha es de dos, no de cinco.
      final progreso = await _conDias([5, 4, 3, 1, 0]);
      expect(progreso.racha, 2);
    });

    test('con el último día ayer sigue viva', () async {
      // Ayer cuenta a propósito: si se cortara a la medianoche, el que
      // practica todas las noches la perdería por entrar 23:58 un día y
      // 00:02 el otro. Hoy es el plazo para sostenerla.
      final progreso = await _conDias([2, 1]);
      expect(progreso.racha, 2);
    });

    test('con el último día anteayer está cortada', () async {
      final progreso = await _conDias([3, 2]);
      expect(progreso.racha, 0);
    });

    test('volver después de cortarla la reinicia en uno, no la retoma', () async {
      final progreso = await _conDias([9, 8, 7, 6, 5]);
      expect(progreso.racha, 0, reason: 'cortada antes de practicar');
      progreso.practico();
      expect(progreso.racha, 1, reason: 'empieza una nueva, no sigue la de cinco');
    });

    test('sobrevive al recorte de los días viejos', () async {
      // `_dias` sólo conserva los últimos 60 y el recorte pasa al
      // practicar, así que hay que practicar para que el test valga: si
      // la racha se contara de la lista, acá daría 60 y no 81.
      final progreso = await _conDias([for (var d = 80; d >= 1; d--) d]);
      expect(progreso.racha, 80, reason: 'el último día fue ayer: sigue viva');
      progreso.practico();
      expect(progreso.racha, 81);
    });

    test('el archivo de la versión de las luces no empieza de cero', () async {
      // Los diez que ya tienen la app actualizan a esta versión con un
      // archivo sin racha guardada. Se cuenta de los días, que sí están.
      final progreso = await _conDias([2, 1, 0], viejo: true);
      expect(progreso.racha, 3);
    });

    test('un archivo viejo sin días tampoco rompe', () async {
      final progreso = await _conDias([], viejo: true);
      expect(progreso.racha, 0);
    });
  });

  group('lo que dice la barra', () {
    test('en cero no reta con un 0: dice qué hacer', () {
      expect(comoVaLaRacha(0), 'Arrancá hoy');
    });

    test('uno va en singular', () {
      expect(comoVaLaRacha(1), 'día practicando');
    });

    test('de dos para arriba, en plural', () {
      expect(comoVaLaRacha(2), 'días seguidos');
      expect(comoVaLaRacha(80), 'días seguidos');
    });

    test('el renglón de abajo nombra la lección que toca', () {
      expect(
        queHacerAhora(sigue: (ciudad: 'Olbia', leccion: 'Di dove sei?')),
        'Seguís en Olbia · Di dove sei?',
      );
    });

    test('sin nada que seguir lo dice, en vez de quedar vacío', () {
      expect(queHacerAhora(), 'Terminaste todo lo que hay por ahora');
    });
  });

  group('loQueSigue', () {
    test('devuelve la primera sin hacer', () {
      final progreso = _progreso()..termino('olbia-1');
      final sigue = loQueSigue(_camino(), progreso);
      expect(sigue?.ciudad, 'Olbia');
      expect(sigue?.leccion, 'Segunda');
    });

    test('de una ciudad sin lecciones no se pasa', () {
      // Es la regla con la que el mapa decide qué ciudad está abierta:
      // ofrecer algo de más adelante sería mandar a una puerta cerrada.
      final progreso = _progreso()
        ..termino('olbia-1')
        ..termino('olbia-2');
      expect(loQueSigue(_camino(), progreso), isNull);
    });

    test('sin camino no hay nada que seguir', () {
      expect(loQueSigue(const [], _progreso()), isNull);
    });
  });
}

Progreso _progreso() => Progreso(carpeta: () async => null);

/// Un progreso cargado de un archivo con esos días puestos, contados para
/// atrás desde hoy. Con [viejo] el archivo se escribe como lo dejaba la
/// versión de las luces: sin racha, y con los campos que ya no se usan.
Future<Progreso> _conDias(List<int> diasAtras, {bool viejo = false}) async {
  final hoy = DateTime.now();
  String comoTexto(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  final carpeta = await Directory.systemTemp.createTemp('racha');
  final dias = [
    for (final atras in diasAtras) comoTexto(hoy.subtract(Duration(days: atras))),
  ];
  File('${carpeta.path}/$archivoProgreso').writeAsStringSync(
    jsonEncode({
      'aciertos': 3,
      'dias': dias,
      'hechas': const <String>[],
      if (viejo) ...{
        'luces': 4,
        'haciaLaLuz': 1,
        'ultimaContada': 'olbia-3',
        'diaDeLaUltima': comoTexto(hoy),
      } else
        'racha': _seguidosDesdeElFinal(dias),
    }),
  );

  final progreso = Progreso(carpeta: () async => carpeta);
  await progreso.cargar();
  return progreso;
}

/// Lo que la app habría guardado: los días seguidos hasta el último.
int _seguidosDesdeElFinal(List<String> dias) {
  if (dias.isEmpty) return 0;
  final puestos = dias.toSet();
  var dia = DateTime.parse((dias.toList()..sort()).last);
  var cuantos = 0;
  String comoTexto(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
  while (puestos.contains(comoTexto(dia))) {
    cuantos++;
    dia = dia.subtract(const Duration(days: 1));
  }
  return cuantos;
}

List<Ciudad> _camino() => [
  const Ciudad(
    id: 'olbia',
    nombre: 'Olbia',
    lecciones: [
      Leccion(id: 'olbia-1', titulo: 'Primera'),
      Leccion(id: 'olbia-2', titulo: 'Segunda'),
    ],
  ),
  const Ciudad(id: 'roma', nombre: 'Roma', lecciones: []),
];
