// Los assets de Ci y Ne: que el JSON que se publica sirva de verdad.
//
// Son el mismo molde que el del via, pero con una diferencia que cambia qué
// hay que medir: acá los cuatro botones son siempre ci, ne, lo y la, y varias
// frases de la sección «ci» se contestan con otra. Eso es a propósito —el
// error que importa no es escribir mal la partícula sino elegir la que no
// va— y por eso lo que se chequea no es que todas respondan «ci», sino que
// la sección enseñe lo suyo y que haya contraste.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/constantes.dart';
import 'package:tukyliano/modelos/particella.dart';

Map<String, dynamic> _crudo(String archivo) =>
    jsonDecode(File(archivo).readAsStringSync()) as Map<String, dynamic>;

void main() {
  for (final (nombre, archivo, suya) in [
    ('ci', assetCi, 'ci'),
    ('ne', assetNe, 'ne'),
  ]) {
    group('el asset del $nombre', () {
      final crudo = _crudo(archivo);
      final datos = DatosParticelle.desdeJson(crudo);

      test('no se descartó ninguna frase al leerlo', () {
        // desdeJson tira las frases sin hueco o con la correcta afuera de
        // los botones. Si el JSON trae una así, acá se nota.
        expect(datos.frases.length, (crudo['frases'] as List).length);
      });

      test('hay suficientes para que no se repitan enseguida', () {
        expect(datos.frases.length, greaterThanOrEqualTo(20));
      });

      test('todas tienen hueco, traducción y explicación', () {
        for (final frase in datos.frases) {
          expect(frase.frase, contains(hueco), reason: frase.frase);
          expect(frase.espanol, isNotEmpty, reason: frase.frase);
          expect(frase.explicacion, isNotEmpty, reason: frase.frase);
        }
      });

      test('cada frase ofrece cuatro botones distintos', () {
        for (final frase in datos.frases) {
          expect(frase.opciones.length, 4, reason: frase.frase);
          expect(frase.opciones.toSet().length, 4, reason: frase.frase);
          expect(frase.opciones, contains(frase.correcta), reason: frase.frase);
        }
      });

      test('la mayoría practica la partícula de la sección', () {
        // La mayoría y no todas: las que se contestan con otra son las que
        // enseñan a distinguirlas.
        final suyas = datos.frases
            .where((f) => f.correcta.toLowerCase() == suya)
            .length;
        expect(suyas / datos.frases.length, greaterThan(0.6));
      });

      test('hay contraste: algunas se contestan con otra', () {
        // Sin esto la sección se contesta apretando siempre el mismo botón,
        // y no se aprende nada.
        final otras = datos.frases
            .where((f) => f.correcta.toLowerCase() != suya)
            .length;
        expect(otras, greaterThanOrEqualTo(3));
      });

      test('la correcta no cae siempre en el mismo botón', () {
        final posiciones = {
          for (final frase in datos.frases)
            frase.opciones.indexOf(frase.correcta),
        };
        expect(posiciones.length, greaterThan(1));
      });

      test('no hay frases repetidas', () {
        final todas = datos.frases.map((f) => f.frase).toList();
        expect(todas.toSet().length, todas.length);
      });

      test('la frase resuelta no deja el hueco a la vista', () {
        for (final frase in datos.frases) {
          expect(frase.resuelta, isNot(contains(hueco)), reason: frase.frase);
          expect(frase.resuelta, contains(frase.correcta), reason: frase.frase);
        }
      });
    });
  }

  test('ci y ne no se pisan: ninguna frase está en los dos', () {
    // Pasaría fácil copiando una de contraste de un archivo al otro, y el
    // alumno la vería dos veces sin saber por qué.
    final deCi = DatosParticelle.desdeJson(
      _crudo(assetCi),
    ).frases.map((f) => f.frase).toSet();
    final deNe = DatosParticelle.desdeJson(
      _crudo(assetNe),
    ).frases.map((f) => f.frase).toSet();

    expect(deCi.intersection(deNe), isEmpty);
  });
}
