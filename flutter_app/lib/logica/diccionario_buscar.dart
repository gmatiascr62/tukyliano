import '../modelos/diccionario.dart';
import 'pronunciacion.dart' show normalizar;

/// Lo que se encontró para un pedido de traducción.
class Traduccion {
  const Traduccion({
    required this.pedido,
    required this.comoSeDice,
    required this.desdeItaliano,
    required this.completa,
    this.vieneDe = '',
  });

  /// Lo que se pidió traducir, tal como se escribió.
  final String pedido;

  /// Cómo se dice del otro lado.
  final String comoSeDice;

  /// True si lo que se pidió era italiano. Sirve para no tener que adivinar
  /// después en qué idioma leerlo en voz alta.
  final bool desdeItaliano;

  /// False cuando era una frase y alguna palabra no estaba: lo que se
  /// devuelve es palabra por palabra, con los huecos tal como vinieron.
  final bool completa;

  /// La palabra de diccionario que se usó, cuando lo que se pidió era una
  /// forma conjugada. Vacío cuando se encontró la palabra tal cual.
  ///
  /// Se muestra, no se esconde: ver "abbia → avere: haber, tener" enseña
  /// algo que "abbia: haber, tener" no enseña. Y si la forma está mal
  /// resuelta, se nota, en vez de quedar como una traducción rara.
  final String vieneDe;
}

/// Busca lo que está entre almohadillas.
///
/// Primero prueba en italiano y después en español. El orden importa con las
/// que existen en los dos idiomas —"carta", "burro"— y gana el italiano
/// porque es el idioma que se está leyendo: quien marca una palabra está
/// leyendo italiano y quiere saber qué dice.
///
/// Null cuando no encontró absolutamente nada.
Traduccion? traducir(Diccionario diccionario, String pedido) {
  // El apóstrofo curvo pasa a recto antes que nada. Los textos de
  // Wikisource lo usan —"all’erta", "d’un", "ch’io"— y el diccionario
  // guarda el recto, así que sin esto la elisión no se parte nunca y
  // "d’un" se busca como "dun", que no existe. Son 146 palabras de las
  // veintidós fábulas: tres de cada cien.
  final limpio = pedido.replaceAll('’', "'").replaceAll('‘', "'").trim();
  if (limpio.isEmpty) return null;

  // Primero la frase entera: hay entradas de más de una palabra ("ieri
  // sera"), y si la frase está, es mejor que armarla pedazo por pedazo.
  final entera = _buscarUna(diccionario, limpio);
  if (entera != null) {
    return Traduccion(
      pedido: limpio,
      comoSeDice: entera.$1,
      desdeItaliano: entera.$2,
      completa: true,
      vieneDe: entera.$3,
    );
  }

  final palabras = limpio.split(RegExp(r'\s+'));
  if (palabras.length < 2) return null;

  // Una frase que no está entera se arma palabra por palabra. No es una
  // traducción buena, pero alcanza para entender de qué habla, que es lo que
  // se pidió. Las que no están quedan como vinieron, a la vista.
  final partes = <String>[];
  var encontradas = 0;
  var italianas = 0;
  for (final palabra in palabras) {
    final hallada = _buscarUna(diccionario, palabra);
    if (hallada == null) {
      partes.add(palabra);
    } else {
      partes.add(hallada.$1);
      encontradas++;
      if (hallada.$2) italianas++;
    }
    // En una frase no se dice de qué palabra viene cada pedazo: sería un
    // renglón por palabra para algo que se lee de un vistazo.
  }
  if (encontradas == 0) return null;

  return Traduccion(
    pedido: limpio,
    comoSeDice: partes.join(' '),
    desdeItaliano: italianas * 2 >= encontradas,
    completa: encontradas == palabras.length,
  );
}

/// (cómo se dice, era italiano, de qué palabra vino) para una palabra sola.
///
/// Null cuando no está de ninguna manera.
(String, bool, String)? _buscarUna(Diccionario diccionario, String palabra) {
  final clave = normalizar(palabra);
  if (clave.isEmpty) return null;

  final tal = diccionario.italiano[clave];
  if (tal != null && tal.isNotEmpty) return (tal.join(', '), true, '');

  // El acento del final es lo único que distingue "partì" (salió) de
  // "parti" (partes), y normalizar lo borra. Se mira antes: sin esto
  // "partì" salía como "parto" y "finì" como "hasta".
  final delPasado = _pasadoConTilde(diccionario, palabra, clave);
  if (delPasado != null) return delPasado;

  // Primero todo lo que esté tal cual en el diccionario, probando las
  // formas de cada idioma. Esto va antes que la tabla de conjugaciones
  // porque cuando la palabra está, esa es la buena: "vale" es una palabra
  // italiana y además una forma de "valere", y corresponde mostrar la
  // palabra.
  for (final (mapa, esItaliano, comoPodriaSer) in [
    (diccionario.italiano, true, _comoPodriaSerEnItaliano),
    (diccionario.espanol, false, _comoPodriaSerEnEspanol),
  ]) {
    for (final forma in comoPodriaSer(clave)) {
      final encontrada = mapa[forma];
      if (encontrada != null && encontrada.isNotEmpty) {
        if (esItaliano && forma != clave) {
          final lasDos = _siTambienEsVerbo(diccionario, clave, forma);
          if (lasDos != null) return lasDos;
        }
        return (encontrada.join(', '), esItaliano, '');
      }
    }
  }

  // Y recién después la tabla de conjugaciones, con TODAS las formas que
  // se probaron antes y no solo con la palabra entera.
  //
  // Que hubiera que decirlo lo descubrió un test: "ch’abbia" se parte en
  // "ch" y "abbia", "abbia" está en la tabla y viene de "avere", y aun
  // así no se encontraba, porque los pedazos de la elisión se buscaban
  // únicamente en el diccionario. Lo mismo con el apócope: "avean" probaba
  // "aveano" contra el diccionario, donde no está, y nunca contra la
  // tabla, donde sí.
  for (final forma in _comoPodriaSerEnItaliano(clave)) {
    final base = diccionario.formas[forma];
    if (base == null) continue;
    final encontrada = diccionario.italiano[base];
    if (encontrada != null && encontrada.isNotEmpty) {
      return (encontrada.join(', '), true, base);
    }
  }
  return null;
}

/// Las dos lecturas, cuando la regla de plurales y la tabla de formas
/// dicen cosas distintas.
///
/// La regla adivina un plural: "chiesi" sería el plural de "chiesa", que
/// es "iglesia". La tabla, que sale de Wiktionary, sabe que es "chiedere".
/// En la novela de Tuky, contada en pasado, eso pasaba en cada página:
/// "sorrise" salía "sonrisa", "aprii" salía "abría".
///
/// Cuál de las dos es depende de la frase, y eso un diccionario no lo ve.
/// Así que se muestran las dos, cada una con su palabra, la de la tabla
/// primero. Pero solo si dicen cosas distintas: "altre" viene de "altra" o
/// de "altro", y mostrar "otro · otra" sería ruido.
(String, bool, String)? _siTambienEsVerbo(
  Diccionario diccionario,
  String clave,
  String laDelPlural,
) {
  // Con apóstrofo no: "un'auto" se busca por pedazos, y la tabla de la
  // palabra entera no dice nada de esos pedazos.
  if (clave.contains("'")) return null;
  final base = diccionario.formas[clave];
  if (base == null || base == laDelPlural) return null;
  final deLaTabla = diccionario.italiano[base];
  final delPlural = diccionario.italiano[laDelPlural];
  if (deLaTabla == null || deLaTabla.isEmpty || delPlural == null) {
    return null;
  }
  if (_dicenLoMismo(deLaTabla, delPlural)) return null;
  return (
    '${deLaTabla.join(', ')} ($base) · ${delPlural.join(', ')} ($laDelPlural)',
    true,
    '',
  );
}

/// Si dos traducciones son la misma palabra con otro género o número.
bool _dicenLoMismo(List<String> unas, List<String> otras) {
  String raiz(String t) => normalizar(t).replaceAll(RegExp(r'[aos]$'), '');
  final deUnas = unas.map(raiz).toSet();
  return otras.map(raiz).any(deUnas.contains);
}

/// "partì" → partire, "parlò" → parlare, "credè" → credere.
///
/// El pasado de la tercera persona termina en vocal con acento, y eso
/// alcanza para saber de qué verbo viene sin tabla.
(String, bool, String)? _pasadoConTilde(
  Diccionario diccionario,
  String palabra,
  String clave,
) {
  final limpia = palabra.trim().toLowerCase();
  if (clave.contains(' ') || limpia.length < 3) return null;
  const finales = {'ì': 'ire', 'ò': 'are', 'è': 'ere'};
  final terminacion = finales[limpia[limpia.length - 1]];
  if (terminacion == null) return null;
  final verbo = '${clave.substring(0, clave.length - 1)}$terminacion';
  final encontrada = diccionario.italiano[verbo];
  if (encontrada == null || encontrada.isEmpty) return null;
  return (encontrada.join(', '), true, verbo);
}

/// Las formas con las que vale la pena buscar una palabra italiana.
///
/// Un diccionario lista lemas: trae "bambino" y no "bambini", "nuovo" y no
/// "nuove". Y la elisión pega dos palabras en una ("dall'Italia"), así que
/// también se prueban los pedazos.
///
/// Son intentos, no gramática: se prueban en orden y gana el primero que esté
/// en el diccionario, así que una forma inventada que no existe no molesta a
/// nadie.
Iterable<String> _comoPodriaSerEnItaliano(String palabra) sync* {
  yield palabra;

  if (palabra.contains("'")) {
    for (final pedazo in palabra.split("'")) {
      if (pedazo.length > 1) yield pedazo;
    }
  }

  if (palabra.length < 3) return;
  final sinUltima = palabra.substring(0, palabra.length - 1);
  final ultima = palabra[palabra.length - 1];

  switch (ultima) {
    case 'i':
      // bambini → bambino, chiavi → chiave, amiche → amica
      if (palabra.endsWith('hi')) yield '${palabra.substring(0, palabra.length - 2)}co';
      yield '${sinUltima}o';
      yield '${sinUltima}e';
      yield '${sinUltima}a';
    case 'e':
      if (palabra.endsWith('he')) yield '${palabra.substring(0, palabra.length - 2)}ca';
      yield '${sinUltima}a';
      yield '${sinUltima}o';
    case 'a':
      // nuova → nuovo
      yield '${sinUltima}o';
  }

  // El apócope del verso: la palabra pierde la última sílaba para entrar
  // en el metro. "contar" por contare, "ciel" por cielo, "facciam" por
  // facciamo, "avean" por aveano. En italiano moderno casi no pasa; en
  // las fábulas del siglo XIX pasa en cada renglón.
  //
  // Va último de todo a propósito. Es el intento menos confiable que hay
  // —agregarle una vocal a cualquier cosa acierta de casualidad— así que
  // solo corre cuando nada más encontró nada.
  if ('lnrm'.contains(ultima)) {
    yield '${palabra}e';
    yield '${palabra}o';
    yield '${palabra}a';
  }
}

/// Lo mismo para el español, donde el plural es más fácil: se saca la s.
Iterable<String> _comoPodriaSerEnEspanol(String palabra) sync* {
  yield palabra;
  if (palabra.endsWith('es') && palabra.length > 3) {
    yield palabra.substring(0, palabra.length - 2);
  }
  if (palabra.endsWith('s') && palabra.length > 2) {
    yield palabra.substring(0, palabra.length - 1);
  }
}
