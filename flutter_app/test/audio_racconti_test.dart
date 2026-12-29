// La voz grabada de los racconti.
//
// Los catorce cuentos cortos son los únicos textos de la app que viajan con
// su audio adentro del APK: no se bajan, que es lo que los distingue. El
// riesgo propio de eso es que el texto y el audio se separen —alguien
// corrige una frase y el mp3 sigue diciendo la vieja— y eso no da ningún
// error: se oye una frase mientras está marcada otra, y sólo se nota
// escuchando el cuento entero.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/repositorio_audio_racconti.dart';
import 'package:tukyliano/datos/repositorio_racconti.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Map<String, CuentoGrabado> grabados;
  late RepositorioRacconti cuentos;

  setUpAll(() async {
    grabados = await RepositorioAudioRacconti(
      leerAsset: (cual) async => File(cual).readAsStringSync(),
    ).cargar();
    cuentos = RepositorioRacconti(
      leerAsset: (cual) async => File(cual).readAsStringSync(),
      cliente: MockClient((_) async => http.Response('', 404)),
      carpeta: () async => null,
    );
    await cuentos.cargar();
  });

  test('los catorce cuentos cortos tienen voz grabada', () {
    final sueltos = [
      for (final obra in cuentos.datos.obras)
        if (!obra.tieneCapitulos) obra.id,
    ];
    expect(sueltos, isNotEmpty);
    for (final id in sueltos) {
      expect(grabados.containsKey(id), isTrue, reason: id);
    }
  });

  test('el mp3 de cada uno está adentro del APK', () {
    for (final cuento in grabados.values) {
      final mp3 = File('assets/audio/${cuento.archivo}');
      expect(mp3.existsSync(), isTrue, reason: cuento.archivo);
      expect(mp3.lengthSync(), greaterThan(10 * 1024), reason: cuento.archivo);
    }
  });

  test('hay un tiempo por renglón, ni uno más ni uno menos', () {
    // Lo que de verdad se rompe. Un tiempo de menos no deja un hueco:
    // corre todos los renglones que siguen, y tocar el renglón doce
    // reproduce el once.
    for (final racconto in cuentos.datos.racconti) {
      final grabado = grabados[racconto.id];
      if (grabado == null) continue;
      expect(
        grabado.renglones.length,
        racconto.lineas.length,
        reason: '${racconto.id}: volvé a correr '
            'scripts/armar_audio_racconti.py',
      );
    }
  });

  test('los tiempos van en orden y caben en el audio', () {
    for (final cuento in grabados.values) {
      var anterior = Duration.zero;
      for (var i = 0; i < cuento.renglones.length; i++) {
        final (desde, hasta) = cuento.renglones[i];
        expect(hasta, greaterThan(desde), reason: '${cuento.id} $i');
        expect(desde, greaterThanOrEqualTo(anterior), reason: '${cuento.id} $i');
        anterior = desde;
      }
      final ultimo = cuento.renglones.last.$2.inMilliseconds / 1000;
      expect(ultimo, lessThanOrEqualTo(cuento.segundos + 0.5),
          reason: cuento.id);
      // Y el último renglón termina cerca del final: si terminara mucho
      // antes, es que el audio tiene cola de más o que faltan renglones.
      expect(ultimo, greaterThan(cuento.segundos - 2), reason: cuento.id);
    }
  });

  test('ningún mp3 quedó sin usar', () {
    final usados = {for (final c in grabados.values) '${c.id}.mp3'};
    final enDisco = Directory('assets/audio/racconti')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toSet();
    expect(enDisco.difference(usados), isEmpty);
  });
}
