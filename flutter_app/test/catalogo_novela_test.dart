import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Que cada novela diga lo mismo en los dos lados.
///
/// Las dos novelas largas viven en dos archivos: en `racconti.json` para
/// leerlas, con la traducción al lado, y en su catálogo de Escuchar para
/// escucharlas, con los tiempos de cada renglón. Son dos pantallas con
/// dos formatos, así que el texto está escrito dos veces.
///
/// Escrito, no pensado dos veces: los catálogos los arma un script a
/// partir de `racconti.json`. Este test es la otra mitad de esa
/// decisión, y es la que importa. Sin él, corregir una frase en la
/// novela y olvidarse de volver a correr el script deja los dos
/// archivos distintos **en silencio**: en la app se vería el renglón
/// iluminado diciendo una cosa mientras la voz dice otra, y eso no lo
/// nota nadie hasta que lo escucha entero.
///
/// Para volver a armar uno:
///     python3 scripts/armar_novela.py ferrante CARPETA
///
/// donde CARPETA es la del cuaderno de Colab, con los mp3 y los json de
/// los tiempos.
void main() {
  final racconti =
      jsonDecode(File('assets/racconti.json').readAsStringSync())
          as Map<String, dynamic>;

  // novela -> serie en racconti.json, archivo del catálogo, rama del audio.
  const novelas = {
    'ferrante': ('il-segreto-dei-ferrante', 'ferrante.json', 'audios-ferrante'),
    'tuky': ('tuky-e-il-messaggio-di-domani', 'tuky.json', 'audios-tuky'),
  };

  for (final MapEntry(key: nombre, value: (serie, archivo, rama))
      in novelas.entries) {
    group(nombre, () {
      final catalogo =
          jsonDecode(File('assets/$archivo').readAsStringSync())
              as Map<String, dynamic>;
      final capitulos = [
        for (final r in racconti['racconti'] as List)
          if ((r as Map)['serie'] == serie) r,
      ];
      final escuchables = catalogo['capitulos'] as List;

      test('la novela está en racconti.json', () {
        // Si esto falla, los otros test de esta novela comparan listas
        // vacías contra listas vacías y pasan sin mirar nada.
        expect(capitulos, isNotEmpty, reason: serie);
      });

      test('están los mismos capítulos, en el mismo orden', () {
        // Los id del catálogo llevan guión bajo porque así los escribe el
        // script; los de racconti.json llevan guión.
        expect(
          escuchables.map((c) => ((c as Map)['id'] as String).replaceAll('_', '-')),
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
                'scripts/armar_novela.py $nombre',
          );
        }
      });

      test('cada renglón lleva su traducción, la misma que en la novela', () {
        // El castellano viaja en el catálogo para poder mostrarlo debajo de
        // cada renglón mientras suena. Es el mismo de racconti.json, copiado
        // por el script: no hay una traducción nueva que mantener, y si
        // alguien corrige una frase allá y no vuelve a armar el catálogo,
        // acá se entera.
        for (var i = 0; i < capitulos.length; i++) {
          final leidos = [
            for (final l in capitulos[i]['lineas'] as List)
              (l as Map)['es'] as String,
          ];
          final escuchados = [
            for (final r in (escuchables[i] as Map)['renglones'] as List)
              (r as Map)['es'] as String? ?? '',
          ];
          expect(escuchados.where((e) => e.isEmpty), isEmpty,
              reason: '${capitulos[i]['id']}: hay renglones sin traducción');
          expect(
            escuchados,
            orderedEquals(leidos),
            reason:
                '${capitulos[i]['id']}: la traducción del catálogo no '
                'coincide con la de racconti.json. Volvé a correr '
                'scripts/armar_novela.py $nombre',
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
        // audio vive en una rama aparte, fuera del APK, que si no pesaría
        // 60 MB más entre las dos novelas. Si alguien renombra o borra esa
        // rama, la descarga se rompe y este test no se entera —no sale a
        // internet—, pero al menos deja escrito a dónde apunta.
        expect(catalogo['base'] as String, startsWith('https://'));
        expect(catalogo['base'] as String, endsWith('/$rama'));
      });
    });
  }
}
