import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Dónde está cada frase de un cuento grabado.
///
/// Los tiempos no se midieron escuchando: ElevenLabs los devolvió junto
/// con el audio, carácter por carácter, en el mismo pedido que lo generó.
/// Por eso se puede tocar un renglón y oír ese renglón en vez de arrancar
/// el cuento desde el principio.
class CuentoGrabado {
  const CuentoGrabado({
    required this.id,
    required this.segundos,
    required this.renglones,
  });

  final String id;
  final double segundos;

  /// Desde y hasta de cada renglón, en el mismo orden que el cuento.
  final List<(Duration, Duration)> renglones;

  String get archivo => 'racconti/$id.mp3';

  /// Cuál se está diciendo en este momento. -1 si ninguno: entre dos
  /// renglones hay un silencio corto y ahí no hay nada marcado, que es
  /// mejor que dejar iluminado el anterior como si siguiera hablando.
  int cualSuena(Duration donde) {
    for (var i = 0; i < renglones.length; i++) {
      final (desde, hasta) = renglones[i];
      if (donde >= desde && donde < hasta) return i;
    }
    return -1;
  }

  /// Null si ese renglón no existe. Pasa cuando alguien corrigió el texto
  /// y agregó una frase sin volver a grabar: ahí ese renglón se lee con
  /// el motor de voz y los demás siguen sonando.
  (Duration, Duration)? donde(int renglon) =>
      renglon >= 0 && renglon < renglones.length ? renglones[renglon] : null;

  static Duration _comoDuracion(Object? segundos) =>
      Duration(milliseconds: ((segundos as num? ?? 0) * 1000).round());

  static CuentoGrabado desdeJson(String id, Map<String, dynamic> datos) =>
      CuentoGrabado(
        id: id,
        segundos: (datos['segundos'] as num? ?? 0).toDouble(),
        renglones: [
          for (final r in (datos['renglones'] as List? ?? []))
            (
              _comoDuracion((r as Map)['desde']),
              _comoDuracion(r['hasta']),
            ),
        ],
      );
}

/// Qué cuentos tienen voz grabada.
///
/// Hoy son trece de catorce: falta la telefonata, que es un diálogo entre
/// dos varones y necesita una segunda voz masculina. El que no está acá
/// se sigue leyendo con el motor de voz del celular, que es como estaban
/// todos hasta ahora, así que no tenerlo no rompe nada.
class RepositorioAudioRacconti {
  RepositorioAudioRacconti({Future<String> Function(String)? leerAsset})
      : _leerAsset = leerAsset ?? rootBundle.loadString;

  final Future<String> Function(String) _leerAsset;

  static const String _elArchivo = 'assets/racconti_audio.json';

  Map<String, CuentoGrabado> _cuentos = const {};
  bool _cargado = false;

  Map<String, CuentoGrabado> get cuentos => _cuentos;

  CuentoGrabado? deCuento(String id) => _cuentos[id];

  Future<Map<String, CuentoGrabado>> cargar() async {
    if (_cargado) return _cuentos;
    try {
      final datos = jsonDecode(await _leerAsset(_elArchivo));
      _cuentos = {
        for (final entrada in (datos['cuentos'] as Map).entries)
          entrada.key as String: CuentoGrabado.desdeJson(
            entrada.key as String,
            (entrada.value as Map).cast<String, dynamic>(),
          ),
      };
    } catch (_) {
      // Sin catálogo, todos los cuentos se leen con el motor de voz. Es lo
      // que hacían antes de que existiera esto: se pierde la voz buena, no
      // la pantalla.
      _cuentos = const {};
    }
    _cargado = true;
    return _cuentos;
  }
}
