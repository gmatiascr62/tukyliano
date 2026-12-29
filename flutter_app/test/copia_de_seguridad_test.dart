// Las reglas de la copia de seguridad de Android.
//
// Android guarda los archivos privados de la app en el Drive del usuario y
// los devuelve al reinstalar o al estrenar teléfono. Qué se lleva y qué no
// lo dicen dos archivos XML, y equivocarse ahí no da ningún error: la copia
// simplemente guarda de más o de menos, y eso recién se nota meses después,
// en un teléfono nuevo, cuando ya no hay forma de arreglarlo.
//
// Por eso se mide acá. No se puede probar la restauración de verdad sin un
// celular, pero sí se puede cuidar lo que de verdad se rompe: que las rutas
// sean las que la app usa, que los dos XML digan lo mismo, y que ningún
// archivo nuevo quede sin decidir.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _copia = 'android/app/src/main/res/xml/reglas_de_copia.xml';
const _extraccion = 'android/app/src/main/res/xml/reglas_de_extraccion.xml';

/// La carpeta donde path_provider guarda todo en Android.
///
/// No es `files`, que es donde uno la buscaría: getApplicationDocumentsDirectory
/// pide la carpeta con getDir("flutter") y Android le pone el prefijo "app_".
/// Escribir la ruta mal no da error, sólo hace que no se copie nada.
const _carpeta = 'app_flutter/';

/// Lo que tiene que viajar: lo único que el alumno no puede recuperar.
const _debenViajar = {
  'progreso.json',
  'invitacion.txt',
  // Cómo prefiere leer. No es irrecuperable como el progreso —se vuelve a
  // elegir con un toque— pero tampoco es contenido bajado, así que
  // restaurarla no puede tapar nada nuevo, y pesa cincuenta bytes.
  'preferencias.json',
};

/// Lo que NO tiene que viajar, y la razón de cada uno. Si mañana aparece un
/// archivo nuevo que no está en ninguna de las dos listas, el último test
/// falla y obliga a decidir en vez de dejarlo al azar.
const Map<String, String> _noViajan = {
  'frases.json': 'se baja solo; uno viejo taparía al nuevo',
  'articoli.json': 'se baja solo',
  'preposizioni.json': 'se baja solo',
  'via.json': 'se baja solo',
  'ci.json': 'se baja solo',
  'ne.json': 'se baja solo',
  'racconti.json': 'se baja solo',
  'verbos_local.json': 'se baja solo',
  'quien_soy.txt': 'si se copia, dos teléfonos comparten el cupo diario',
  'cargando_modelo.marca': 'marca temporal de una sesión',
  // Lo encontró este mismo test en su primera corrida, que es para lo que
  // está. Es el APK que la app se baja sola para actualizarse: pesa cien
  // megas, no tiene sentido guardarlo, y además todo ese mecanismo
  // desaparece el día que la app se publique en Google Play, que actualiza
  // sola.
  'Tukyliano.apk': 'descarga temporal del actualizador',
};

String _leer(String ruta) => File(ruta).readAsStringSync();

/// Los `path=` de un XML de reglas.
Set<String> _incluidos(String xml) =>
    RegExp(r'path="([^"]+)"').allMatches(xml).map((m) => m[1]!).toSet();

/// Todos los archivos que la app escribe en el celular, sacados del código.
///
/// Se leen de las fuentes y no de una lista a mano para que agregar uno
/// nuevo no pase desapercibido.
Set<String> _losQueLaAppEscribe() {
  final nombres = <String>{};
  final patron = RegExp(
    r"""(?:const String|static const String)\s+\w*[Aa]rchivo\w*\s*=\s*'([^']+)'""",
  );
  for (final archivo in Directory('lib').listSync(recursive: true)) {
    if (archivo is! File || !archivo.path.endsWith('.dart')) continue;
    for (final m in patron.allMatches(archivo.readAsStringSync())) {
      final nombre = m[1]!;
      // Las rutas de assets no son archivos del celular.
      if (nombre.startsWith('assets/')) continue;
      nombres.add(nombre);
    }
  }
  return nombres;
}

void main() {
  test('las reglas existen y están declaradas en el manifiesto', () {
    final manifiesto = _leer('android/app/src/main/AndroidManifest.xml');

    expect(File(_copia).existsSync(), isTrue);
    expect(File(_extraccion).existsSync(), isTrue);
    expect(
      manifiesto,
      contains('android:fullBackupContent="@xml/reglas_de_copia"'),
    );
    expect(
      manifiesto,
      contains('android:dataExtractionRules="@xml/reglas_de_extraccion"'),
      reason: 'Android 12 en adelante mira este, no el otro',
    );
    expect(manifiesto, contains('android:allowBackup="true"'));
  });

  test('viaja el progreso y el código, y nada más', () {
    for (final ruta in [_copia, _extraccion]) {
      final incluidos = _incluidos(_leer(ruta));
      expect(
        incluidos.map((p) => p.replaceFirst(_carpeta, '')).toSet(),
        _debenViajar,
        reason: ruta,
      );
    }
  });

  test('las rutas apuntan a app_flutter, que es donde la app escribe', () {
    // El error que no avisa: con "files/" las reglas son válidas, el APK
    // compila, y la copia se lleva exactamente nada.
    for (final ruta in [_copia, _extraccion]) {
      for (final incluido in _incluidos(_leer(ruta))) {
        expect(incluido, startsWith(_carpeta), reason: '$ruta: $incluido');
      }
    }
  });

  test('los dos archivos dicen lo mismo', () {
    // Son dos porque Android cambió de formato, no porque tengan que
    // diferir. Que uno se actualice y el otro no es el olvido fácil.
    expect(_incluidos(_leer(_copia)), _incluidos(_leer(_extraccion)));
  });

  test('el de Android 12 contesta los dos casos por separado', () {
    final xml = _leer(_extraccion);
    expect(xml, contains('<cloud-backup>'));
    expect(
      xml,
      contains('<device-transfer>'),
      reason: 'sin esto, el pase de un teléfono al otro no se lleva nada',
    );
  });

  test('ningún archivo del celular quedó sin decidir', () {
    // El que de verdad cuida esto a futuro. Si alguien agrega un archivo
    // nuevo y no dice si viaja o no, acá se entera.
    final sinDecidir = _losQueLaAppEscribe()
        .where((n) => !_debenViajar.contains(n) && !_noViajan.containsKey(n))
        .toSet();

    expect(
      sinDecidir,
      isEmpty,
      reason:
          'estos archivos los escribe la app y nadie dijo si entran en la '
          'copia de seguridad: $sinDecidir. Agregalos a _debenViajar (y a '
          'los dos XML) o a _noViajan con el motivo.',
    );
  });
}
