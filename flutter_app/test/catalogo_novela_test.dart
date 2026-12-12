import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Que la novela diga lo mismo en los dos lados.
///
/// «Il segreto dei Ferrante» vive en dos archivos: en `racconti.json`
/// para leerla, con la traducción al lado, y en `ferrante.json` para
/// escucharla, con los tiempos de cada renglón. Son dos pantallas con
/// dos formatos, así que el texto está escrito dos veces.
///
/// Escrito, no pensado dos veces: `ferrante.json` lo arma un script a
/// partir de `racconti.json`. Este test es la otra mitad de esa
/// decisión, y es la que importa. Sin él, corregir una frase en la
/// novela y olvidarse de volver a correr el script deja los dos
/// archivos distintos **en silencio**: en la app se vería el renglón
/// iluminado diciendo una cosa mientras la voz dice otra, y eso no lo
/// nota nadie hasta que lo escucha entero.
///
/// Para volver a armarlo:
///     python3 scripts/armar_catalogo_novela.py il-segreto-dei-ferrante \
///         flutter_app/assets/ferrante.json --base ... --titulo ... --autor ...
void main() {
  final racconti =
      jsonDecode(File('assets/racconti.json').readAsStringSync())
          as Map<String, dynamic>;
  final catalogo =
      jsonDecode(File('assets/ferrante.json').readAsStringSync())
          as Map<String, dynamic>;

  final capitulos = [
    for (final r in racconti['racconti'] as List)
      if ((r as Map)['serie'] == 'il-segreto-dei-ferrante') r,
  ];
  final escuchables = catalogo['capitulos'] as List;

  test('están los mismos capítulos, en el mismo orden', () {
    expect(
      escuchables.map((c) => (c as Map)['id']),
      orderedEquals(capitulos.map((c) => c['id'])),
    );
  });

  test('cada renglón dice exactamente lo mismo que en la novela', () {
    // Lo que de verdad protege este archivo. Compara frase por frase y
    // no sólo la cantidad: cambiar una palabra sin cambiar el número de
    // renglones es el caso que se escapa.
    for (var i = 0; i < capitulos.length; i++) {
      final leidos = [
        for (final l in capitulos[i]['lineas'] as List)
          (l as Map)['it'] as String,
      ];
      final escuchados = [
        for (final r in (escuchables[i] as Map)['renglones'] as List)
          (r as Map)['t'] as String,
      ];
      expect(
        escuchados,
        orderedEquals(leidos),
        reason:
            '${capitulos[i]['id']}: el catálogo de Escuchar no '
            'dice lo mismo que racconti.json. Volvé a correr '
            'scripts/armar_catalogo_novela.py',
      );
    }
  });

  group('los tiempos', () {
    test('cada renglón empieza antes de terminar', () {
      for (final c in escuchables) {
        for (final r in (c as Map)['renglones'] as List) {
          final desde = ((r as Map)['desde'] as num).toDouble();
          final hasta = (r['hasta'] as num).toDouble();
          expect(
            desde,
            lessThanOrEqualTo(hasta),
            reason: '${c['id']}: ${r['t']}',
          );
        }
      }
    });

    test('los renglones van en orden y no se pisan', () {
      // Si dos se pisan, la pantalla ilumina dos a la vez o salta uno.
      for (final c in escuchables) {
        final rs = (c as Map)['renglones'] as List;
        for (var i = 0; i < rs.length - 1; i++) {
          expect(
            ((rs[i] as Map)['hasta'] as num).toDouble(),
            lessThanOrEqualTo(
              ((rs[i + 1] as Map)['desde'] as num).toDouble() + 0.01,
            ),
            reason: '${c['id']}: el renglón $i se pisa con el siguiente',
          );
        }
      }
    });

    test('ninguno cae fuera del audio', () {
      for (final c in escuchables) {
        final rs = (c as Map)['renglones'] as List;
        final ultimo = ((rs.last as Map)['hasta'] as num).toDouble();
        expect(
          ultimo,
          lessThanOrEqualTo((c['segundos'] as num).toDouble() + 1),
          reason: '${c['id']}: el último renglón termina después del audio',
        );
      }
    });
  });

  test('todos los capítulos declaran su audio y cuánto pesa', () {
    // El peso lo usa la app para avisar cuánto se va a bajar. En cero
    // diría «0 MB» y nadie sabría qué está por descargar.
    for (final c in escuchables) {
      expect((c as Map)['archivo'], isNotEmpty, reason: '${c['id']}');
      expect(c['segundos'] as num, greaterThan(0), reason: '${c['id']}');
      expect(c['bytes'] as num, greaterThan(0), reason: '${c['id']}');
    }
  });

  test('el catálogo dice de dónde se bajan los audios', () {
    // Sin base no hay de dónde bajarlos y la pantalla queda muda. El
    // audio vive en la rama audios-ferrante, como el de Tuky vive en
    // audios-tuky: fuera del APK, que si no pesaría 17 MB más. Si alguien
    // renombra o borra esa rama, la descarga se rompe y este test no se
    // entera —no sale a internet—, pero al menos deja escrito a dónde
    // apunta.
    expect(catalogo['base'] as String, startsWith('https://'));
    expect(catalogo['base'] as String, contains('audios-ferrante'));
  });
}
