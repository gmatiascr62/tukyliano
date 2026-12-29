import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/datos/repositorio_racconti.dart';
import 'package:tukyliano/logica/preposiciones.dart';
import 'package:tukyliano/modelos/articulo.dart';
import 'package:tukyliano/modelos/novela.dart';
import 'package:tukyliano/modelos/racconto.dart';
import 'package:tukyliano/pantallas/pantalla_biblioteca.dart';
import 'package:tukyliano/widgets/portada_racconto.dart';

final _json = File('assets/racconti.json').readAsStringSync();
final _datos = DatosRacconti.desdeJson(
  jsonDecode(_json) as Map<String, dynamic>,
);

/// Los sustantivos que ya se practican en Articoli, en singular y en plural.
final _sustantivos = () {
  final crudo = jsonDecode(File('assets/articoli.json').readAsStringSync());
  final datos = DatosArticoli.desdeJson(crudo as Map<String, dynamic>);
  return {
    for (final s in datos.sustantivos) ...[
      s.italiano.toLowerCase(),
      if (s.tienePlural) s.italianoPlural.toLowerCase(),
    ],
  };
}();

const _articulos = [
  'il',
  'lo',
  'la',
  "l'",
  'i',
  'gli',
  'le',
  'un',
  'uno',
  'una',
  "un'",
];

/// Palabras de puro andamiaje: no son vocabulario que haya que aprender, son
/// las que sostienen cualquier frase.
const _gramatica = [
  'e',
  'ed',
  'ma',
  'o',
  'che',
  'non',
  'ci',
  'si',
  'mi',
  'ti',
  'ne',
];

RepositorioRacconti _repo({
  String? asset,
  String remoto = '',
  int codigo = 404,
}) => RepositorioRacconti(
  leerAsset: (_) async => asset ?? _json,
  cliente: MockClient((_) async => http.Response(remoto, codigo)),
  // Sin carpeta: en los tests no hay path_provider, así que no se cachea.
  carpeta: () async => null,
);

/// Parte un texto italiano en palabras.
///
/// El apóstrofo queda pegado a lo de la izquierda, que es como funciona la
/// elisión: "l'acqua" son dos palabras, l' y acqua.
/// Los renglones que valen para decidir si algo es «largo».
///
/// De un cuento suelto, los suyos. De un capítulo, los de la obra entera:
/// la excusa de ser largo la tiene la novela, no cada uno de sus pedazos.
int _loQueCuentaDeLargo(Racconto r) => r.serie.isEmpty
    ? r.lineas.length
    : _datos.racconti
          .where((otro) => otro.serie == r.serie)
          .fold(0, (suma, otro) => suma + otro.lineas.length);

Set<String> _palabras(String texto) {
  final limpio = texto
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll("'", "' ")
      .replaceAll(RegExp(r'[.,!?;:«»"()]'), ' ');
  return limpio.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
}

/// Todo lo que se da por sabido: lo que ya se practica en otras secciones más
/// lo que el JSON declara como común.
final _conocidas = <String>{
  ..._articulos,
  ..._gramatica,
  "d'", // di elidido: un po' d'acqua
  for (final p in preposicionesSimples) ...formasDe(p),
  ..._sustantivos,
  for (final p in _datos.vocabularioComun) ..._palabras(p.italiano),
  for (final n in _datos.nombres) n.toLowerCase(),
};

/// Las palabras que declara el propio cuento. Se parten por "/" para que una
/// sola entrada cubra las dos formas ("caldo/calda").
Set<String> _declaradas(Racconto r) => {
  for (final p in r.vocabulario)
    for (final alt in p.italiano.split('/')) ..._palabras(alt),
};

void main() {
  group('el asset de cuentos', () {
    test('tiene cuentos y ninguno se descartó al leerlo', () {
      expect(_datos.racconti, isNotEmpty);
      final crudo = jsonDecode(_json) as Map<String, dynamic>;
      expect(_datos.racconti.length, (crudo['racconti'] as List).length);
    });

    test('ninguna palabra sale de la nada, en los graduados', () {
      // Esta es la que hace que "cuento graduado" sea algo verificado y no
      // una promesa: cada palabra italiana tiene que estar practicada en otra
      // sección o declarada en el vocabulario del cuento. Si se cuela una
      // palabra nueva sin glosar, acá salta.
      //
      // Los que declaran graduado:false quedan afuera a propósito: la novela
      // usa todos los tiempos verbales y glosarlos uno por uno daría cientos
      // de entradas. La marca es por cuento justamente para no aflojar esto
      // para todos.
      for (final r in _datos.racconti.where((r) => r.graduado)) {
        final declaradas = _declaradas(r);
        for (final linea in r.lineas) {
          for (final palabra in _palabras(linea.italiano)) {
            expect(
              _conocidas.contains(palabra) || declaradas.contains(palabra),
              isTrue,
              reason: '"$palabra" en "${r.id}" no está en ningún lado',
            );
          }
        }
      }
    });

    test('no hay vocabulario declarado que después no se use', () {
      // Si sobra una entrada es que la frase cambió y la glosa quedó
      // colgada, tapando un agujero futuro.
      for (final r in _datos.racconti) {
        final usadas = {
          for (final linea in r.lineas) ..._palabras(linea.italiano),
        };
        for (final p in r.vocabulario) {
          final formas = {
            for (final alt in p.italiano.split('/')) ..._palabras(alt),
          };
          expect(
            formas.any(usadas.contains),
            isTrue,
            reason: '"${p.italiano}" de "${r.id}" no se usa en el cuento',
          );
        }
      }
    });

    test('cada renglón trae las dos lenguas', () {
      for (final r in _datos.racconti) {
        for (final linea in r.lineas) {
          expect(linea.italiano, isNotEmpty, reason: r.id);
          expect(
            linea.espanol,
            isNotEmpty,
            reason: '${r.id}: ${linea.italiano}',
          );
        }
      }
    });

    test('cada cuento trae título en los dos idiomas y vocabulario', () {
      for (final r in _datos.racconti) {
        expect(r.titulo, isNotEmpty, reason: r.id);
        expect(r.tituloEspanol, isNotEmpty, reason: r.id);
        expect(r.vocabulario, isNotEmpty, reason: r.id);
      }
    });

    test('cada glosa del vocabulario tiene traducción', () {
      for (final r in _datos.racconti) {
        for (final p in r.vocabulario) {
          expect(p.espanol, isNotEmpty, reason: '${r.id}: ${p.italiano}');
        }
      }
    });

    test('no hay ids repetidos', () {
      final ids = _datos.racconti.map((r) => r.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('ningún cuento es demasiado corto ni interminable', () {
      // Con menos de ocho renglones no es un cuento, es un ejemplo. El techo
      // es alto a propósito: los largos son justamente los que valen la pena
      // cuando ya se lee un poco, pero sin scroll infinito.
      for (final r in _datos.racconti) {
        expect(r.lineas.length, greaterThanOrEqualTo(8), reason: r.id);
        expect(r.lineas.length, lessThanOrEqualTo(60), reason: r.id);
      }
    });

    test('hay al menos un cuento largo y uno corto', () {
      // Si se fueran todos para el mismo lado, no habría por dónde empezar
      // ni adónde llegar.
      final largos = _datos.racconti.map((r) => r.lineas.length);
      expect(largos.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(15));
      expect(largos.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(30));
    });

    test('un cuento corto no puede zafar de ser graduado', () {
      // La marca es una excepción para los largos, no una puerta para dejar
      // de glosar. Contar cuántos son graduados no sirve como límite: una
      // novela de veinticinco capítulos gana por número siendo una sola
      // obra. Lo que sí se puede exigir es que quien no glosa tenga la
      // excusa de ser largo. Un cuento de doce renglones no la tiene.
      //
      // En un capítulo, esa excusa es la de la obra y no la suya: el que
      // lee el capítulo 23 de «Tuky» viene de leer seiscientos renglones,
      // aunque ese capítulo tenga diecisiete. Antes esto se medía por
      // capítulo y pasaba de casualidad, porque los diez de Ferrante son
      // todos de más de treinta. Donde la regla sigue mordiendo igual es
      // donde importa: un cuento suelto corto sigue teniendo que glosar.
      for (final r in _datos.racconti.where((r) => !r.graduado)) {
        expect(_loQueCuentaDeLargo(r), greaterThanOrEqualTo(30), reason: r.id);
      }
    });

    test('los cortos siguen todos graduados', () {
      for (final r in _datos.racconti.where(
        (r) => _loQueCuentaDeLargo(r) < 30,
      )) {
        expect(r.graduado, isTrue, reason: r.id);
      }
    });

    test('los no graduados igual glosan lo que hace falta', () {
      // No prometen cubrirlo todo, pero un cuento sin ninguna glosa sería
      // ilegible.
      for (final r in _datos.racconti.where((r) => !r.graduado)) {
        expect(r.vocabulario.length, greaterThanOrEqualTo(10), reason: r.id);
      }
    });

    test('los capítulos de la novela salen en orden', () {
      // Comparten nivel, así que el desempate tiene que ser el orden del
      // JSON. Sin eso saldrían barajados y la novela no se podría leer.
      for (final prefijo in ['ferrante-', 'tuky-']) {
        final capitulos = _datos.racconti
            .where((r) => r.id.startsWith(prefijo))
            .map((r) => r.id)
            .toList();
        expect(capitulos, isNotEmpty, reason: prefijo);
        expect(
          capitulos,
          orderedEquals(List.of(capitulos)..sort()),
          reason: prefijo,
        );
      }
    });

    test('cada novela es una sola entrada de la lista, con sus capítulos', () {
      // Los capítulos de una novela son una obra, no veinticinco cuentos:
      // en la lista tiene que ocupar un renglón.
      //
      // Antes esto decía `novelas.length == 1` y nombraba a Ferrante. Con
      // la segunda novela eso se volvió falso, y el número escrito a mano
      // habría vuelto a romperse con la tercera. Ahora se comprueba cada
      // una contra el prefijo de sus ids, que es lo que de verdad importa:
      // que estén todos, en orden, y que ninguno se escape de la serie.
      final novelas = {
        for (final o in _datos.obras.where((o) => o.tieneCapitulos))
          o.titulo: o,
      };
      expect(
        novelas.keys,
        containsAll(<String>[
          'Il segreto dei Ferrante',
          'Tuky e il messaggio di domani',
        ]),
      );

      for (final esperada in <(String, String, int)>[
        ('Il segreto dei Ferrante', 'ferrante', 10),
        ('Tuky e il messaggio di domani', 'tuky', 25),
      ]) {
        final (titulo, prefijo, cuantos) = esperada;
        final novela = novelas[titulo];
        expect(novela, isNotNull, reason: titulo);
        expect(novela!.capitulos.length, cuantos, reason: titulo);
        expect(
          novela.capitulos.map((c) => c.id),
          orderedEquals([
            for (var i = 1; i <= cuantos; i++)
              '$prefijo-${i.toString().padLeft(2, '0')}',
          ]),
          reason: titulo,
        );
      }
    });

    test('los cuentos sueltos siguen siendo uno cada uno', () {
      final sueltos = _datos.obras.where((o) => !o.tieneCapitulos);

      // El número crece cada vez que una ciudad estrena su cuento, así
      // que se cuenta de los datos en vez de escribirlo a mano: lo que
      // importa es que ninguno se cuele adentro de una serie.
      expect(sueltos.length, greaterThanOrEqualTo(12));
      for (final obra in sueltos) {
        expect(obra.serie, isEmpty, reason: obra.titulo);
      }
    });

    test('todos los capítulos declaran la misma serie y el mismo título', () {
      // Un typo en la marca partiría la novela en dos tarjetas.
      final capitulos = _datos.racconti.where(
        (r) => r.id.startsWith('ferrante-'),
      );

      expect(capitulos.map((c) => c.serie).toSet(), {
        'il-segreto-dei-ferrante',
      });
      expect(capitulos.map((c) => c.serieTitulo).toSet(), {
        'Il segreto dei Ferrante',
      });
      expect(capitulos.map((c) => c.serieTituloEspanol).toSet().length, 1);
    });

    test('cada capítulo dice qué número es en su título', () {
      for (final (i, capitulo)
          in _datos.obras
              .firstWhere((o) => o.tieneCapitulos)
              .capitulos
              .indexed) {
        expect(
          capitulo.titulo,
          startsWith('Capitolo ${i + 1} ·'),
          reason: capitulo.id,
        );
        expect(
          capitulo.tituloEspanol,
          startsWith('Capítulo ${i + 1} ·'),
          reason: capitulo.id,
        );
      }
    });

    test('las fotos que declara un cuento están en el APK', () {
      // El JSON se actualiza solo, las fotos vienen adentro del APK: si el
      // cuento nombra una que no está, el cuadro no aparecería y nadie se
      // enteraría hasta abrirlo.
      for (final r in _datos.racconti.where((r) => r.tieneFotos)) {
        final esperadas = [
          r.fotoTapa,
          r.fotoPortada,
          for (var i = 0; i < r.lineas.length; i++)
            if (r.fotoDeLinea(i).isNotEmpty) r.fotoDeLinea(i),
        ];
        for (final foto in esperadas) {
          expect(
            File(rutaDeFoto(foto)).existsSync(),
            isTrue,
            reason: '${r.id}: falta ${rutaDeFoto(foto)}',
          );
        }
      }
    });

    test('la tapa de una obra con capítulos también está', () {
      // La novela declara su propia tapa, aparte de la de cada capítulo: es
      // la que se ve en la lista de cuentos.
      for (final obra in _datos.obras.where((o) => o.tieneCapitulos)) {
        for (final foto in [obra.fotoTapa, obra.fotoPortada]) {
          expect(foto, isNotEmpty, reason: obra.titulo);
          expect(
            File(rutaDeFoto(foto)).existsSync(),
            isTrue,
            reason: '${obra.titulo}: falta ${rutaDeFoto(foto)}',
          );
        }
      }
    });

    test('la obra no usa la tapa de su primer capítulo', () {
      // Si las compartieran, la lista mostraría "Capitolo 1" como si fuera la
      // tapa de la novela entera.
      for (final obra in _datos.obras.where((o) => o.tieneCapitulos)) {
        expect(
          obra.fotoPortada,
          isNot(obra.capitulos.first.fotoPortada),
          reason: obra.titulo,
        );
      }
    });

    test('no sobra ninguna foto sin usar', () {
      // Si sobra un archivo es que la frase cambió y el cuadro quedó colgado,
      // pesando en el APK para nada.
      final usadas = {
        for (final r in _datos.racconti.where((r) => r.tieneFotos)) ...[
          '${r.fotoTapa}.jpg',
          '${r.fotoPortada}.jpg',
          for (var i = 0; i < r.lineas.length; i++)
            if (r.fotoDeLinea(i).isNotEmpty) '${r.fotoDeLinea(i)}.jpg',
        ],
        // Las de la obra entera, que no son de ningún capítulo en particular.
        for (final o in _datos.obras.where(
          (o) => o.fotoPortada.isNotEmpty,
        )) ...['${o.fotoTapa}.jpg', '${o.fotoPortada}.jpg'],
        // Y las tapas que usa la Biblioteca y no salen de racconti.json:
        // las de las novelas y las de las dos colecciones prestadas.
        for (final n in Novela.values.where((n) => n.tapa.isNotEmpty))
          '${n.tapa}.jpg',
        '$tapaDeLasFavole.jpg',
        '$tapaDelPodcast.jpg',
      };
      final enDisco = Directory('assets/racconti')
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toSet();

      expect(enDisco.difference(usadas), isEmpty);
    });

    test('el cuento con fotos las reparte por la historia', () {
      final gatto = _datos.racconti.firstWhere(
        (r) => r.id == 'il-gatto-ha-fame',
      );
      final conCuadro = [
        for (var i = 0; i < gatto.lineas.length; i++)
          if (gatto.fotoDeLinea(i).isNotEmpty) i,
      ];

      // Los cuadros van en las frases que ilustran, no todos juntos al final.
      expect(conCuadro.length, 8);
      expect(gatto.fotoDeLinea(4), 'gatto-1');
      expect(gatto.fotoDeLinea(11), 'gatto-8');
      // Y ningún número repetido.
      final numeros = gatto.lineas.map((l) => l.cuadro).where((c) => c > 0);
      expect(numeros.toSet().length, numeros.length);
    });

    test('un cuadro sin cuento con fotos no tiene sentido', () {
      for (final r in _datos.racconti.where((r) => !r.tieneFotos)) {
        expect(r.lineas.every((l) => l.cuadro == 0), isTrue, reason: r.id);
      }
    });

    test('cada cuento pide una portada que existe', () {
      // Un nombre mal escrito no rompe nada (se usa la de por defecto), pero
      // el cuento se vería genérico sin que nadie se diera cuenta.
      for (final r in _datos.racconti) {
        expect(r.imagen, isNotEmpty, reason: r.id);
        expect(portadas, contains(r.imagen), reason: r.id);
      }
    });

    test('los capítulos de la novela comparten la portada', () {
      final novela = _datos.obras.firstWhere((o) => o.tieneCapitulos);

      expect(novela.imagen, 'mistero');
      expect(novela.capitulos.map((c) => c.imagen).toSet(), {'mistero'});
    });

    test('los cuentos seguidos no repiten portada', () {
      // Dos tarjetas iguales pegadas se leen como la misma cosa.
      final imagenes = _datos.obras.map((o) => o.imagen).toList();

      for (var i = 1; i < imagenes.length; i++) {
        expect(imagenes[i], isNot(imagenes[i - 1]), reason: 'obra $i');
      }
    });

    test('vienen ordenados de más fácil a más difícil', () {
      final niveles = _datos.racconti.map((r) => r.nivel).toList();
      expect(niveles, orderedEquals(List.of(niveles)..sort()));
    });

    test('hay cuentos de los tres temas', () {
      final crudo = jsonDecode(_json) as Map<String, dynamic>;
      final temas = {
        for (final r in crudo['racconti'] as List)
          (r as Map<String, dynamic>)['tema'],
      };
      expect(temas, containsAll(['cotidiano', 'italia', 'trabajo']));
    });
  });

  group('agrupar en obras', () {
    /// Tres cuentos, dos de ellos capítulos de la misma obra.
    DatosRacconti mezcla({String serie = 'saga'}) => DatosRacconti.desdeJson(
      jsonDecode('''
          {"racconti": [
            {"id": "suelto", "titulo": "Suelto",
             "lineas": [{"it": "Ciao.", "es": "Hola."}]},
            {"id": "cap-1", "titulo": "Capitolo 1", "serie": "$serie",
             "serie_titulo": "La saga", "serie_titulo_es": "La saga en español",
             "lineas": [{"it": "Uno.", "es": "Uno."}]},
            {"id": "cap-2", "titulo": "Capitolo 2", "serie": "$serie",
             "serie_titulo": "La saga",
             "lineas": [{"it": "Due.", "es": "Dos."}]}
          ]}
        ''')
          as Map<String, dynamic>,
    );

    test('los capítulos de una serie entran en una obra sola', () {
      final obras = mezcla().obras;

      expect(obras.length, 2);
      expect(obras.first.titulo, 'Suelto');
      expect(obras.first.tieneCapitulos, isFalse);
      expect(obras.last.titulo, 'La saga');
      expect(obras.last.tituloEspanol, 'La saga en español');
      expect(obras.last.capitulos.map((c) => c.id), ['cap-1', 'cap-2']);
    });

    test('un cuento suelto también es una obra, de un capítulo', () {
      // Así la pantalla tiene una sola clase de cosa para mostrar.
      final suelto = mezcla().obras.first;

      expect(suelto.capitulos.single.id, 'suelto');
      expect(suelto.serie, isEmpty);
    });

    test('la obra queda en el lugar de su primer capítulo', () {
      // Si se fuera al final, la lista dejaría de ir de fácil a difícil.
      final obras = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "cap-1", "serie": "saga", "serie_titulo": "La saga",
           "nivel": 1, "lineas": [{"it": "Uno.", "es": "Uno."}]},
          {"id": "otro", "titulo": "Otro", "nivel": 2,
           "lineas": [{"it": "Ciao.", "es": "Hola."}]},
          {"id": "cap-2", "serie": "saga", "serie_titulo": "La saga",
           "nivel": 1, "lineas": [{"it": "Due.", "es": "Dos."}]}
        ]}
      ''')
            as Map<String, dynamic>,
      ).obras;

      expect(obras.map((o) => o.titulo), ['La saga', 'Otro']);
      expect(obras.first.capitulos.length, 2);
    });

    test('el nivel y las frases de la obra salen de sus capítulos', () {
      final saga = mezcla().obras.last;

      expect(saga.nivel, saga.capitulos.first.nivel);
      expect(saga.cuantasLineas, 2);
    });

    test('sin serie_titulo se usa el título del primer capítulo', () {
      final obras = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "cap-1", "titulo": "Capitolo 1", "serie": "saga",
           "lineas": [{"it": "Uno.", "es": "Uno."}]}
        ]}
      ''')
            as Map<String, dynamic>,
      ).obras;

      expect(obras.single.titulo, 'Capitolo 1');
    });
  });

  group('DatosRacconti.desdeJson', () {
    test('descarta el cuento sin renglones', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "uno", "lineas": [{"it": "Ciao.", "es": "Hola."}]},
          {"id": "vacio", "lineas": []}
        ]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti.single.id, 'uno');
    });

    test('descarta el cuento sin id, que no se podría abrir', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [{"lineas": [{"it": "Ciao.", "es": "Hola."}]}]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti, isEmpty);
    });

    test('sin título usa el id', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [{"id": "uno", "lineas": [{"it": "Ciao.", "es": "Hola."}]}]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti.single.titulo, 'uno');
    });

    test('graduado es true si el JSON no dice nada', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "callado", "lineas": [{"it": "Ciao.", "es": "Hola."}]},
          {"id": "marcado", "graduado": false,
           "lineas": [{"it": "Ciao.", "es": "Hola."}]}
        ]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti[0].graduado, isTrue);
      expect(datos.racconti[1].graduado, isFalse);
    });

    test('a igual nivel mantiene el orden del JSON', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "cap1", "nivel": 6, "lineas": [{"it": "a", "es": "a"}]},
          {"id": "cap2", "nivel": 6, "lineas": [{"it": "b", "es": "b"}]},
          {"id": "facil", "nivel": 1, "lineas": [{"it": "c", "es": "c"}]},
          {"id": "cap3", "nivel": 6, "lineas": [{"it": "d", "es": "d"}]}
        ]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti.map((r) => r.id), [
        'facil',
        'cap1',
        'cap2',
        'cap3',
      ]);
    });

    test('ordena por nivel', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('''
        {"racconti": [
          {"id": "dificil", "nivel": 3, "lineas": [{"it": "a", "es": "a"}]},
          {"id": "facil", "nivel": 1, "lineas": [{"it": "b", "es": "b"}]}
        ]}
      ''')
            as Map<String, dynamic>,
      );

      expect(datos.racconti.map((r) => r.id), ['facil', 'dificil']);
    });

    test('un JSON vacío no rompe', () {
      final datos = DatosRacconti.desdeJson(
        jsonDecode('{}') as Map<String, dynamic>,
      );
      expect(datos.racconti, isEmpty);
      expect(datos.vocabularioComun, isEmpty);
      expect(datos.nombres, isEmpty);
    });
  });

  group('RepositorioRacconti', () {
    test('carga los cuentos del asset', () async {
      final repo = _repo();
      await repo.cargar();

      expect(repo.datos.racconti.length, _datos.racconti.length);
      expect(repo.version, _datos.version);
    });

    test('un asset ilegible lo deja vacío en vez de tirar', () async {
      final repo = _repo(asset: 'esto no es JSON');
      await repo.cargar();

      expect(repo.datos.racconti, isEmpty);
    });

    test('cargar dos veces no duplica', () async {
      final repo = _repo();
      await repo.cargar();
      await repo.cargar();

      expect(repo.datos.racconti.length, _datos.racconti.length);
    });

    test('una versión más nueva reemplaza a la del asset', () async {
      final repo = _repo(
        codigo: 200,
        remoto: '''
        {"version": 99, "racconti": [
          {"id": "nuevo", "titulo": "Nuovo", "titulo_es": "Nuevo",
           "lineas": [{"it": "Ciao.", "es": "Hola."}]}
        ]}
      ''',
      );
      await repo.cargar();

      expect(await repo.verificarActualizacion(), isTrue);
      expect(repo.version, 99);
      expect(repo.datos.racconti.single.id, 'nuevo');
    });

    test('una versión igual o más vieja no cambia nada', () async {
      final repo = _repo(codigo: 200, remoto: '{"version": 1, "racconti": []}');
      await repo.cargar();

      expect(await repo.verificarActualizacion(), isFalse);
      expect(repo.datos.racconti, isNotEmpty);
    });

    test('sin internet se sigue con los que ya están', () async {
      final repo = RepositorioRacconti(
        leerAsset: (_) async => _json,
        cliente: MockClient(
          (_) async => throw const SocketException('sin red'),
        ),
        carpeta: () async => null,
      );
      await repo.cargar();

      expect(await repo.verificarActualizacion(), isFalse);
      expect(repo.datos.racconti, isNotEmpty);
    });

    test('un JSON remoto roto no borra los cuentos', () async {
      final repo = _repo(codigo: 200, remoto: 'no es json');
      await repo.cargar();

      expect(await repo.verificarActualizacion(), isFalse);
      expect(repo.datos.racconti, isNotEmpty);
    });

    test('guarda la tanda nueva para la próxima vez', () async {
      final dir = Directory.systemTemp.createTempSync('racconti_test');
      addTearDown(() => dir.deleteSync(recursive: true));

      const remoto = '''
        {"version": 50, "racconti": [
          {"id": "nuovo", "lineas": [{"it": "Ciao.", "es": "Hola."}]}
        ]}
      ''';

      final repo = RepositorioRacconti(
        leerAsset: (_) async => _json,
        cliente: MockClient((_) async => http.Response(remoto, 200)),
        carpeta: () async => dir,
      );
      await repo.cargar();
      await repo.verificarActualizacion();

      final despues = RepositorioRacconti(
        leerAsset: (_) async => throw StateError('no debería leer el asset'),
        cliente: MockClient((_) async => http.Response('', 404)),
        carpeta: () async => dir,
      );
      await despues.cargar();

      expect(despues.version, 50);
      expect(despues.datos.racconti.single.id, 'nuovo');
    });
  });
}
