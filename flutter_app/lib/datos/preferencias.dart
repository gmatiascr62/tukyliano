import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String archivoPreferencias = 'preferencias.json';

/// Las elecciones chicas de la app, guardadas en el celular.
///
/// Por ahora es una sola: si la traducción se ve debajo de cada renglón.
/// Vive en un archivo propio y no pegada al progreso porque no es progreso:
/// no se gana ni se pierde, es cómo prefiere leer el que lee, y mezclarla
/// con los aciertos haría que borrar una cosa borre la otra.
///
/// Está en un JSON con nombres adentro en vez de un archivo por elección
/// para que la próxima no obligue a escribir todo esto de nuevo.
///
/// Si no hay dónde escribir —los tests, o un celular raro— vale para la
/// sesión abierta y no se rompe nada: una preferencia que no se pudo
/// guardar es una molestia, no un error.
class Preferencias {
  Preferencias({Future<Directory?> Function()? carpeta})
      : _carpeta = carpeta ?? _carpetaDeLaApp;

  final Future<Directory?> Function() _carpeta;

  static Future<Directory?> _carpetaDeLaApp() =>
      getApplicationDocumentsDirectory();

  /// La traducción arranca **puesta**.
  ///
  /// Es lo que pidió Matías —«prefiero que esté siempre la traducción
  /// abajo»— y también lo que conviene al que recién empieza: el que no
  /// entiende nada ve la frase y abajo qué quiere decir, y el que ya
  /// entiende la saca una vez y no la ve nunca más.
  static const bool traduccionPorOmision = true;

  Map<String, Object?>? _enMemoria;

  Future<File?> _elArchivo() async {
    final dir = await _carpeta();
    if (dir == null) return null;
    return File('${dir.path}/$archivoPreferencias');
  }

  Future<Map<String, Object?>> _todo() async {
    final enMemoria = _enMemoria;
    if (enMemoria != null) return enMemoria;
    try {
      final archivo = await _elArchivo();
      if (archivo != null && archivo.existsSync()) {
        final leido = jsonDecode(archivo.readAsStringSync());
        if (leido is Map) {
          return _enMemoria = Map<String, Object?>.from(leido);
        }
      }
    } catch (_) {
      // Un archivo roto o ilegible se trata como si no estuviera: se vuelve
      // a lo de siempre y la próxima elección lo pisa.
    }
    return _enMemoria = <String, Object?>{};
  }

  Future<void> _guardar(String cual, Object? valor) async {
    final todo = await _todo();
    todo[cual] = valor;
    try {
      final archivo = await _elArchivo();
      await archivo?.writeAsString(jsonEncode(todo));
    } catch (_) {
      // Queda en memoria igual: la elección vale para esta sesión.
    }
  }

  /// Si la traducción se muestra debajo de cada renglón.
  Future<bool> mostrarTraduccion() async {
    final valor = (await _todo())['traduccion'];
    return valor is bool ? valor : traduccionPorOmision;
  }

  Future<void> usarTraduccion(bool mostrar) =>
      _guardar('traduccion', mostrar);
}
