/// Las tres novelas de la Biblioteca.
///
/// Las dos de Matías —Tuky y Ferrante— y Pinocchio, que es de Collodi y
/// está en el mismo estante porque para el que lee es lo mismo: una
/// historia larga partida en capítulos, con audio, que se sigue de a uno.
/// Eso es lo que decidió Matías al armar la Biblioteca, y es lo que se ve
/// en la fila de «Novelas».
///
/// La cuenta de capítulos viaja acá y no se saca del catálogo a propósito.
/// La portada de la Biblioteca la muestra antes de abrir nada, y
/// pinocchio.json pesa casi un mega: leerlo entero para escribir «36
/// capítulos» sería pagar eso cada vez que alguien abre la sección. Un
/// test compara los números contra los catálogos, así que si una novela
/// crece y nadie toca esta lista, se entera.
enum Novela {
  tuky(
    titulo: 'Tuky e il messaggio di domani',
    enEspanol: 'Tuky y el mensaje de mañana',
    archivo: 'assets/tuky.json',
    tapa: 'tuky-tapa',
    dibujo: 'telefono',
    capitulos: 25,
    nivel: 6,
  ),
  ferrante(
    titulo: 'Il segreto dei Ferrante',
    enEspanol: 'El secreto de los Ferrante',
    archivo: 'assets/ferrante.json',
    tapa: 'ferrante-tapa',
    dibujo: 'mistero',
    capitulos: 10,
    nivel: 6,
  ),
  // Sin tapa: es la única de las tres sin dibujo propio, así que le toca
  // el de respaldo hasta que haya uno. El libro con marcador.
  pinocchio(
    titulo: 'Le avventure di Pinocchio',
    enEspanol: 'Las aventuras de Pinocho · Carlo Collodi',
    archivo: 'assets/pinocchio.json',
    tapa: '',
    dibujo: '',
    capitulos: 36,
    nivel: 7,
  );

  const Novela({
    required this.titulo,
    required this.enEspanol,
    required this.archivo,
    required this.tapa,
    required this.dibujo,
    required this.capitulos,
    required this.nivel,
  });

  final String titulo;
  final String enEspanol;

  /// El catálogo de Escuchar, con los capítulos, sus audios y sus tiempos.
  final String archivo;

  /// La foto de tapa en assets/racconti/, sin la extensión. Vacía si no hay.
  ///
  /// La chica (`-tapa`) y no la grande (`-portada`): la grande es la
  /// portada de la novela, con su título dibujado adentro y sus pastillas.
  /// En una tarjeta de ciento sesenta píxeles eso no se lee y además
  /// repite el título que ya va abajo.
  final String tapa;

  /// El dibujo de respaldo, de los de portada_racconto.dart. Vacío usa el
  /// de siempre, que es un libro.
  final String dibujo;

  final int capitulos;
  final int nivel;

  /// Todas usan la misma clave adentro del JSON.
  String get clave => 'capitulos';
}
