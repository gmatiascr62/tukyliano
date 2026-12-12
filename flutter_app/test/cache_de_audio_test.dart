import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/reproductor.dart';

/// Lo mismo que hace AudioPlayer.clearAssetCache: lista la carpeta sin mirar
/// si existe y borra lo que encuentra.
Future<void> _vaciar(Directory carpeta) async {
  await for (final archivo in carpeta.list()) {
    await archivo.delete(recursive: true);
  }
}

void main() {
  late Directory temporal;

  setUp(() => temporal = Directory.systemTemp.createTempSync('cache_audio'));
  tearDown(() => temporal.deleteSync(recursive: true));

  test('en un celular que nunca abrió un episodio no falla', () async {
    // La carpeta todavía no existe. Así fallaba el primer episodio.
    final carpeta = Directory('${temporal.path}/just_audio_cache');

    await expectLater(_vaciar(carpeta), throwsA(isA<PathNotFoundException>()));
    await expectLater(
      ReproductorDeVerdad.vaciarCache(() => _vaciar(carpeta)),
      completes,
    );
  });

  test('si hay audios viejos, los borra', () async {
    File('${temporal.path}/viejo.mp3').writeAsStringSync('viejo');

    await ReproductorDeVerdad.vaciarCache(() => _vaciar(temporal));

    expect(temporal.listSync(), isEmpty);
  });

  test('cualquier otro error no se esconde', () async {
    await expectLater(
      ReproductorDeVerdad.vaciarCache(() async => throw StateError('otro')),
      throwsStateError,
    );
  });
}
