import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String archivoProgreso = 'progreso.json';

/// Cuántos días para atrás se miran para el "practicaste X de los últimos 7".
const int diasDeLaSemana = 7;

/// Lo que se lleva hecho en la app, guardado en el celular.
///
/// Son dos cosas nada más: cuántas veces se acertó desde siempre —de ahí sale
/// el nivel— y qué días se practicó. Alcanza para que la pantalla de inicio
/// tenga algo real que mostrar, y no obliga a llevar la cuenta de cada palabra
/// por separado, que es un paso que se puede dar después.
///
/// Vive en la carpeta privada de la app, igual que la clave de la IA. Si se
/// desinstala la app se pierde: no hay cuenta ni nube, y eso es a propósito.
class Progreso {
  Progreso({Future<Directory?> Function()? carpeta})
    : _carpeta = carpeta ?? _carpetaDeLaApp;

  /// Devuelve null cuando no hay dónde guardar (los tests): ahí el progreso
  /// vale solo para la sesión abierta.
  final Future<Directory?> Function() _carpeta;

  static Future<Directory?> _carpetaDeLaApp() =>
      getApplicationDocumentsDirectory();

  /// Los días viejos no se usan para nada, así que no se guardan para siempre.
  static const int _cuantosDiasGuardar = 60;

  File? _archivo;
  int _aciertos = 0;
  final Set<String> _dias = {};

  /// Días seguidos practicando, contando hasta el último día que se
  /// practicó.
  ///
  /// Se guarda en vez de calcularse de [_dias] porque [_dias] sólo
  /// conserva los últimos [_cuantosDiasGuardar]: una racha más larga que
  /// eso no se podría contar mirando la lista, y justo la racha larga es
  /// la que vale la pena mostrar.
  ///
  /// Puede estar vieja: es la racha del último día practicado, no la de
  /// hoy. El que la lee es [racha], que la da por cortada si ese día ya
  /// quedó lejos.
  int _racha = 0;

  /// Cuántos errores costó cada lección, por id.
  ///
  /// De acá salen las estrellas de la ciudad. Se guarda **el mejor
  /// intento**, nunca el último: si rehacer una lección pudiera bajar las
  /// estrellas, las estrellas empujarían a no practicar, que es lo
  /// contrario de para qué están.
  ///
  /// Una lección hecha puede no estar acá, y eso no es un error: son las
  /// que se hicieron antes de que esto existiera. Ahí no hay nota, y lo
  /// que corresponde es no mostrar estrellas en vez de inventar uná.
  final Map<String, int> _errores = {};

  /// Las lecciones del camino que ya se hicieron, por id.
  ///
  /// Van acá y no en un archivo aparte porque es lo mismo: cuánto llevás
  /// hecho. Un archivo más sería otra cosa que puede faltar, romperse o
  /// quedar desincronizada con ésta.
  final Set<String> _hechas = {};

  /// Cuántas veces se acertó desde que se instaló la app.
  int get aciertos => _aciertos;

  /// Si esa lección del camino ya está hecha.
  bool hizo(String leccion) => _hechas.contains(leccion);

  /// Cuántas de esas lecciones están hechas.
  int cuantasHechas(Iterable<String> lecciones) =>
      lecciones.where(_hechas.contains).length;

  /// Los días seguidos que se viene practicando.
  ///
  /// Está viva mientras el último día practicado sea hoy o ayer. Ayer
  /// cuenta a propósito: si la racha se cortara a la medianoche, el que
  /// practica todas las noches la perdería por abrir la app a las 23:58 un
  /// día y a las 00:02 el otro. Con ayer adentro, el día de hoy es el
  /// plazo para sostenerla, que es lo que invita a volver.
  ///
  /// Cero cuando se cortó, y cero también el que nunca practicó.
  int get racha => practicoHace(0) || practicoHace(1) ? _racha : 0;

  /// El último día que se practicó, o null si nunca.
  ///
  /// De acá sale el momento del aviso: tres días contados desde éste.
  DateTime? get ultimoDiaPracticado =>
      _dias.isEmpty ? null : _comoFecha((_dias.toList()..sort()).last);

  /// De los últimos siete días, en cuántos se practicó.
  int get diasPracticados {
    var cuantos = 0;
    for (var i = 0; i < diasDeLaSemana; i++) {
      if (practicoHace(i)) cuantos++;
    }
    return cuantos;
  }

  /// Si se practicó el día que cae [cuantosDias] para atrás. Cero es hoy.
  ///
  /// El contador de arriba dice cuántos días, y con esto la pantalla puede
  /// mostrar además cuáles: una semana dibujada se lee de un vistazo y el
  /// hueco del día que falta se ve, que es lo que invita a volver.
  bool practicoHace(int cuantosDias) => _dias.contains(
    _comoTexto(DateTime.now().subtract(Duration(days: cuantosDias))),
  );

  static String _comoTexto(DateTime dia) =>
      '${dia.year}-${dia.month.toString().padLeft(2, '0')}-'
      '${dia.day.toString().padLeft(2, '0')}';

  Future<File?> _obtenerArchivo() async {
    if (_archivo != null) return _archivo;
    try {
      final dir = await _carpeta();
      return dir == null
          ? null
          : _archivo = File('${dir.path}/$archivoProgreso');
    } catch (_) {
      return null;
    }
  }

  Future<void> cargar() async {
    try {
      final archivo = await _obtenerArchivo();
      if (archivo == null || !archivo.existsSync()) return;
      final datos = jsonDecode(archivo.readAsStringSync());
      if (datos is! Map<String, dynamic>) return;
      _aciertos = datos['aciertos'] as int? ?? 0;
      _dias
        ..clear()
        ..addAll([
          for (final dia in datos['dias'] as List? ?? []) dia.toString(),
        ]);
      // Las guardadas por una versión anterior no traen esta lista, y eso
      // no es un error: es que todavía no había camino.
      _hechas
        ..clear()
        ..addAll([
          for (final hecha in datos['hechas'] as List? ?? []) hecha.toString(),
        ]);
      // Los archivos guardados por la versión de las luces no traen la
      // racha, pero sí traen los días, así que se cuenta de ahí y nadie
      // empieza de cero por haber actualizado la app. Lo que esos
      // archivos sí traen —luces, haciaLaLuz, ultimaContada,
      // diaDeLaUltima— se ignora y se va solo en el próximo guardado.
      _racha = datos['racha'] as int? ?? _rachaSegunLosDias();
      // Los archivos anteriores a las estrellas no traen esto, y queda
      // vacío a propósito: las ciudades ya terminadas se ven sin
      // estrellas hasta que se rehagan sus lecciones. Lo decidió Matías
      // sabiendo el costo, porque la alternativa era inventar una nota
      // que nadie midió.
      _errores
        ..clear()
        ..addAll({
          for (final cual in (datos['errores'] as Map? ?? {}).entries)
            cual.key.toString(): (cual.value as num).toInt(),
        });
    } catch (_) {
      // Un archivo roto no tiene que impedir usar la app: se arranca de cero.
    }
  }

  /// Una respuesta acertada. Es lo único que sube el nivel.
  void acerto() {
    _aciertos++;
    practico();
  }

  /// Se practicó hoy, más allá de si se acertó o no. Sirve para el contador de
  /// días: entrar y equivocarse también es practicar.
  void practico() {
    final hoy = _comoTexto(DateTime.now());
    final esNuevo = _dias.add(hoy);
    if (esNuevo) {
      // Ayer, que acá ya es "el día anterior al que se acaba de agregar".
      // Si estaba, la racha sigue; si no, hoy es el primer día de una
      // racha nueva, aunque la vieja hubiera sido de cien días.
      _racha = practicoHace(1) ? _racha + 1 : 1;
      _limpiarViejos();
    }
    _guardar();
  }

  /// Se terminó una lección del camino, con [errores] respuestas
  /// erradas.
  ///
  /// Con [errores] en null no se anota nota ninguna: es lo que pasa
  /// cuando la lección no tiene nada que contestar —leer un cuento, por
  /// ejemplo—, y ahí no hay nada que puntuar.
  void termino(String leccion, {int? errores}) {
    _hechas.add(leccion);
    if (errores != null) {
      final antes = _errores[leccion];
      if (antes == null || errores < antes) _errores[leccion] = errores;
    }
    practico();
  }

  /// Cuántos errores costó esa lección, o null si no hay nota.
  int? erroresDe(String leccion) => _errores[leccion];

  /// La racha contada caminando [_dias] para atrás desde el último día
  /// practicado. Sólo se usa para los archivos viejos, que no la traen
  /// guardada; de ahí en adelante la lleva [practico].
  int _rachaSegunLosDias() {
    if (_dias.isEmpty) return 0;
    var dia = _comoFecha((_dias.toList()..sort()).last);
    if (dia == null) return 0;
    var cuantos = 0;
    while (_dias.contains(_comoTexto(dia!))) {
      cuantos++;
      dia = dia.subtract(const Duration(days: 1));
    }
    return cuantos;
  }

  static DateTime? _comoFecha(String texto) {
    final partes = texto.split('-');
    if (partes.length != 3) return null;
    final year = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    final dia = int.tryParse(partes[2]);
    if (year == null || mes == null || dia == null) return null;
    return DateTime(year, mes, dia);
  }

  void _limpiarViejos() {
    if (_dias.length <= _cuantosDiasGuardar) return;
    final ordenados = _dias.toList()..sort();
    _dias
      ..clear()
      ..addAll(ordenados.sublist(ordenados.length - _cuantosDiasGuardar));
  }

  Future<void> _guardar() async {
    try {
      final archivo = await _obtenerArchivo();
      archivo?.writeAsStringSync(
        jsonEncode({
          'aciertos': _aciertos,
          'dias': _dias.toList()..sort(),
          'hechas': _hechas.toList()..sort(),
          'racha': _racha,
          'errores': _errores,
        }),
      );
    } catch (_) {
      // Si no se puede escribir, el progreso igual vale para esta sesión.
    }
  }
}
