// La novela de Tuky para escuchar, con los dibujos adentro del texto.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/repositorio_lecturas.dart';
import 'package:tukyliano/modelos/diccionario.dart';
import 'package:tukyliano/modelos/lectura.dart';
import 'package:tukyliano/pantallas/pantalla_escuchar.dart';
import 'package:tukyliano/pantallas/pantalla_una_lectura.dart';
import 'package:tukyliano/tema.dart';

import 'reproductor_falso.dart';
import 'util_pantalla.dart';

Finder _elDibujo(String archivo) => find.byWidgetPredicate((w) {
  if (w is! Image) return false;
  final imagen = w.image;
  return imagen is AssetImage && imagen.assetName == 'assets/tuky/$archivo';
});

void main() {
  late Lecturas catalogo;

  setUpAll(() async {
    catalogo = await RepositorioLecturas(
      leerAsset: (cual) async => File(cual).readAsStringSync(),
      archivo: QueSeEscucha.tuky.archivo,
      clave: QueSeEscucha.tuky.clave,
    ).cargar();
  });

  test('están los veinticinco, con todo lo que hace falta para sonar', () {
    expect(catalogo.lecturas.length, 25);
    expect(catalogo.base, endsWith('/audios-tuky'));
    for (final capitulo in catalogo.lecturas) {
      expect(capitulo.archivo, endsWith('.mp3'), reason: capitulo.titulo);
      expect(capitulo.segundos, greaterThan(60), reason: capitulo.titulo);
      expect(capitulo.bytes, greaterThan(0), reason: capitulo.titulo);
      // Acá no hay presentación que saltear: se empieza por el título.
      expect(capitulo.dondeEmpiezaDeVerdad, Duration.zero);
    }
  });

  test('el texto es el mismo que se lee en Racconti', () {
    final cuentos =
        (jsonDecode(File('assets/racconti.json').readAsStringSync())['racconti']
                as List)
            .where((c) => c['serie'] == 'tuky-e-il-messaggio-di-domani')
            .toList();
    expect(cuentos.length, catalogo.lecturas.length);
    for (var i = 0; i < cuentos.length; i++) {
      expect(
        catalogo.lecturas[i].renglones.map((r) => r.texto).toList(),
        (cuentos[i]['lineas'] as List).map((l) => l['it']).toList(),
        reason: 'si cambió la novela, correr scripts/armar_novela.py tuky',
      );
    }
  });

  test('los tiempos van en orden, sin huecos y caben en el audio', () {
    for (final capitulo in catalogo.lecturas) {
      var anterior = capitulo.tituloHasta!;
      for (final renglon in capitulo.renglones) {
        expect(renglon.desde, anterior, reason: renglon.texto);
        expect(renglon.hasta!, greaterThan(renglon.desde!),
            reason: renglon.texto);
        anterior = renglon.hasta!;
      }
      expect(anterior.inSeconds, lessThanOrEqualTo(capitulo.segundos + 1));
    }
  });

  test('cada dibujo existe, y los veinticinco capítulos tienen los suyos', () {
    for (final capitulo in catalogo.lecturas) {
      for (final renglon in capitulo.renglones.where((r) => r.tieneDibujo)) {
        expect(File('assets/tuky/${renglon.dibujo}').existsSync(), isTrue,
            reason: renglon.dibujo);
        expect(renglon.proporcion, inInclusiveRange(0.5, 3));
      }
    }
    final cuantos = [5, 5, 5, 5, 6, 6, 6, ...List.filled(18, 6)];
    for (var i = 0; i < cuantos.length; i++) {
      final capitulo = catalogo.lecturas[i];
      expect(capitulo.renglones.where((r) => r.tieneDibujo).length,
          cuantos[i], reason: capitulo.titulo);
    }
  });

  testWidgets('cada dibujo aparece en su escena y no se va enseguida', (
    tester,
  ) async {
    usarPantallaDeCelular(tester);
    for (final capitulo in catalogo.lecturas.where((c) => c.tieneDibujos)) {
      final reproductor = ReproductorFalso();
      await tester.pumpWidget(
        MaterialApp(
          // Cada capítulo arranca de cero, sin el scroll del anterior.
          key: UniqueKey(),
          theme: Tema.datos,
          home: Scaffold(
            body: PantallaUnaLectura(
              lectura: capitulo,
              ruta: '/no/importa/tuky-01.mp3',
              reproductor: reproductor,
              diccionario: const Diccionario(),
              alVolver: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final texto = tester.getRect(find.byType(ListView));
      void seVeEntero(String dibujo, String cuando) {
        expect(_elDibujo(dibujo), findsOneWidget, reason: '$dibujo, $cuando');
        final donde = tester.getRect(_elDibujo(dibujo));
        expect(donde.height, greaterThan(120), reason: dibujo);
        expect(donde.top, greaterThanOrEqualTo(texto.top),
            reason: '$dibujo cortado arriba, $cuando');
        expect(donde.bottom, lessThanOrEqualTo(texto.bottom),
            reason: '$dibujo cortado abajo, $cuando');
      }

      // Se recorre el capítulo como lo recorre el audio, frase por frase.
      // Cada dibujo tiene que verse por lo menos unos segundos. Si la frase
      // que ilustra es corta, eso es seguir a la vista en la siguiente; si es
      // larga, ya se vio mientras sonaba.
      String? recien;
      Duration? desde;
      for (final renglon in capitulo.renglones) {
        reproductor.correrA(renglon.desde! + const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        if (renglon.tieneDibujo) {
          seVeEntero(renglon.dibujo, 'en su frase');
          recien = renglon.dibujo;
          desde = renglon.desde;
        } else if (recien != null &&
            renglon.desde! - desde! < const Duration(seconds: 6)) {
          seVeEntero(recien, 'en la frase siguiente');
          recien = null;
        } else {
          recien = null;
        }
      }
    }
    expect(tester.takeException(), isNull);
  });
}
