import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String archivoInvitacion = 'invitacion.txt';

/// El código de invitación, guardado en el celular.
///
/// El chat y la búsqueda de palabras nuevas pasan por el servidor de Matías,
/// y ese servidor cuesta plata por mensaje. El código es lo único que separa
/// "se lo di a alguien" de "cualquiera que encuentre el APK lo usa": la
/// dirección del servidor viaja adentro de la app, así que esconder el repo
/// no alcanza. Es el único control de verdad.
///
/// No tapa la app. Las lecciones, los cuentos, la pronunciación y el
/// diccionario que viene adentro andan sin código y sin internet: el que
/// baja DueParole sin invitación puede estudiar igual, sólo no gasta la
/// cuota. Lo decidió Matías así.
///
/// Se guarda en texto pelado y no en JSON porque es un renglón. Vive en la
/// carpeta privada de la app, igual que el progreso: si se desinstala se
/// pierde y hay que volver a escribirlo. No hay cuenta ni nube.
class Invitacion {
  Invitacion({Future<Directory?> Function()? carpeta})
    : _carpeta = carpeta ?? _carpetaDeLaApp;

  /// Devuelve null cuando no hay dónde guardar (los tests): ahí el código
  /// vale sólo para la sesión abierta.
  ///
  /// En un test hay que pasarle `() async => null` **siempre**. El de
  /// verdad llama a getApplicationDocumentsDirectory(), que en un widget
  /// test no contesta nunca: no tira error, se queda esperando, y el test
  /// muere a los diez minutos sin decir por qué. Es la misma trampa que
  /// rootBundle con el camino, y costó encontrarla las dos veces.
  final Future<Directory?> Function() _carpeta;

  static Future<Directory?> _carpetaDeLaApp() =>
      getApplicationDocumentsDirectory();

  File? _archivo;
  String _codigo = '';

  /// El código guardado, o vacío si todavía no hay ninguno.
  String get codigo => _codigo;

  /// Si hay alguno escrito. No dice si sirve: eso lo contesta el servidor.
  bool get hay => _codigo.isNotEmpty;

  Future<File?> _obtenerArchivo() async {
    if (_archivo != null) return _archivo;
    try {
      final dir = await _carpeta();
      return dir == null
          ? null
          : _archivo = File('${dir.path}/$archivoInvitacion');
    } catch (_) {
      return null;
    }
  }

  Future<void>? _cargando;

  /// Lo mismo que [cargar], pero una sola vez por más que se llame diez.
  ///
  /// Existe por las pantallas que arman su propio buscador de palabras —la
  /// de los cuentos, por ejemplo—, que están cuatro capas abajo de main. En
  /// vez de pasarles la invitación de mano en mano por toda la app, cada
  /// una lee el mismo archivo la primera vez que la necesita. Después de
  /// [guardar] no hace falta releer: el código ya está en memoria.
  Future<void> listo() => _cargando ??= cargar();

  Future<void> cargar() async {
    try {
      final archivo = await _obtenerArchivo();
      if (archivo == null || !archivo.existsSync()) return;
      _codigo = archivo.readAsStringSync().trim();
    } catch (_) {
      // Un archivo roto o ilegible es lo mismo que no tener código: se
      // vuelve a pedir, que es molesto una vez y no rompe nada.
    }
  }

  /// Guarda el código. Se recorta porque copiar y pegar de un mensaje se
  /// trae espacios y saltos de línea, y un espacio de más lo haría rebotar
  /// sin que se vea por qué.
  Future<void> guardar(String codigo) async {
    _codigo = codigo.trim();
    try {
      final archivo = await _obtenerArchivo();
      if (_codigo.isEmpty) {
        if (archivo?.existsSync() ?? false) archivo!.deleteSync();
        return;
      }
      archivo?.writeAsStringSync(_codigo);
    } catch (_) {
      // Si no se puede escribir, el código igual vale para esta sesión.
    }
  }

  /// Lo borra, para poder escribir otro.
  Future<void> olvidar() => guardar('');
}
