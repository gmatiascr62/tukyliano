import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/datos/descargas.dart';
import 'package:tukyliano/datos/preferencias.dart';
import 'package:tukyliano/datos/repositorio_lecturas.dart';
import 'package:tukyliano/modelos/lectura.dart';
import 'package:tukyliano/pantallas/pantalla_lecturas.dart';
import 'package:tukyliano/tema.dart';

import 'descargas_falsas.dart';
import 'reproductor_falso.dart';
import 'util_pantalla.dart';

/// El catálogo de verdad, el que viaja en el APK.
final _json = File('assets/favole.json').readAsStringSync();

/// Una carpeta de verdad: es lo que en el celular es la carpeta privada.
Directory _carpeta() {
  final dir = Directory.systemTemp.createTempSync('tukyliano_favole');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

DescargasEnElCelular _descargas({
  Directory? dir,
  int estado = 200,
  List<int>? cuerpo,
  Object? explota,
  void Function(String)? anotar,
}) {
  // Una sola carpeta por test. Resolverla adentro del cierre creaba una
  // temporal nueva en cada consulta, y la pantalla consulta veintidós veces
  // seguidas al abrirse.
  final carpeta = dir ?? _carpeta();
  return DescargasEnElCelular(
    carpeta: () async => carpeta,
    cliente: MockClient((pedido) async {
      anotar?.call(pedido.url.toString());
      if (explota != null) throw explota;
      return http.Response.bytes(cuerpo ?? List.filled(64, 7), estado);
    }),
  );
}

/// Unas preferencias de mentira, en una carpeta temporal, con la traducción
/// puesta o sacada de antemano.
Preferencias _preferencias({bool traduccion = true}) {
  final carpeta = _carpeta();
  File('${carpeta.path}/$archivoPreferencias')
      .writeAsStringSync(jsonEncode({'traduccion': traduccion}));
  return Preferencias(carpeta: () async => carpeta);
}

Future<void> _abrir(
  WidgetTester tester, {
  required DescargasFalsas descargas,
  required ReproductorFalso reproductor,
  String? catalogo,
  String clave = 'favole',
  Preferencias? preferencias,
}) async {
  usarPantallaDeCelular(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: Tema.datos,
      home: Scaffold(
        body: PantallaLecturas(
          repositorio: RepositorioLecturas(
            leerAsset: (_) async => catalogo ?? _json,
            clave: clave,
          ),
          descargas: descargas,
          reproductor: reproductor,
          preferencias: preferencias ?? _preferencias(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Un capítulo sin traducción, como los de Pinocchio.
const _sinTraduccion = '''
  {
    "version": 1,
    "base": "https://ejemplo/audios",
    "capitulos": [
      {
        "id": "uno", "titulo": "1. Il messaggio",
        "archivo": "uno.mp3", "segundos": 120, "bytes": 960000,
        "renglones": [
          {"t": "Tuky è un cane.", "desde": 1.0, "hasta": 3.0},
          {"t": "Vive a Olbia.", "desde": 3.0, "hasta": 5.0}
        ]
      }
    ]
  }
''';

/// Un capítulo con traducción, como los de las dos novelas.
const _conTraduccion = '''
  {
    "version": 1,
    "base": "https://ejemplo/audios",
    "deQuien": "Tuky",
    "capitulos": [
      {
        "id": "tuky_01", "titulo": "1. Il messaggio",
        "archivo": "tuky-01.mp3", "segundos": 120, "bytes": 960000,
        "renglones": [
          {"t": "Tuky è un cane.", "es": "Tuky es un perro.",
           "desde": 1.0, "hasta": 3.0},
          {"t": "Vive a Olbia.", "es": "Vive en Olbia.",
           "desde": 3.0, "hasta": 5.0}
        ]
      }
    ]
  }
''';

void main() {
  group('el catálogo', () {
    final datos = jsonDecode(_json) as Map<String, dynamic>;
    final lecturas = (datos['favole'] as List).cast<Map<String, dynamic>>();

    test('tiene fábulas', () {
      expect(lecturas, isNotEmpty);
    });

    test('todas tienen título, archivo, duración y peso', () {
      for (final f in lecturas) {
        expect(f['titulo'], isNotEmpty, reason: '$f');
        expect(f['archivo'], isNotEmpty, reason: '${f['titulo']}');
        expect(f['segundos'], greaterThan(0), reason: '${f['titulo']}');
        expect(f['bytes'], greaterThan(0), reason: '${f['titulo']}');
      }
    });

    test('ninguna pasa de cuatro minutos', () {
      // Es la razón de ser de esta sección: si no entendiste una, perdiste
      // dos minutos y no un capítulo. Una fábula larga rompe el trato.
      for (final f in lecturas) {
        expect(f['segundos'], lessThan(4 * 60), reason: '${f['titulo']}');
      }
    });

    test('los títulos no tienen la codificación rota', () {
      // archive.org devuelve "Il Topo di cittÃÂÃÂ..." en vez de "città".
      // El script lo arregla; esto verifica que lo siga arreglando.
      for (final f in lecturas) {
        expect(f['titulo'], isNot(contains('Ã')), reason: '${f['titulo']}');
      }
    });

    test('cada renglón tiene su traducción, y no es el italiano', () {
      // El castellano va debajo del italiano mientras suena el audio, así
      // que un renglón sin traducir no deja un hueco: corre todos los que
      // siguen y el texto queda diciendo una cosa mientras la voz dice
      // otra. Eso no da ningún error y sólo se nota escuchando la fábula
      // entera, así que se mide acá.
      //
      // Las puso ChatGPT renglón por renglón y las metió
      // scripts/poner_traduccion.py, que compara número por número antes
      // de escribir. Esto es la verificación del resultado.
      for (final f in lecturas) {
        for (final r in (f['renglones'] as List).cast<Map>()) {
          expect(r['es'], isNotNull, reason: '${f['titulo']}: ${r['t']}');
          expect(r['es'], isNotEmpty, reason: '${f['titulo']}: ${r['t']}');
          expect(r['es'], isNot(r['t']), reason: '${f['titulo']}: ${r['t']}');
        }
      }
    });

    test('no hay dos con el mismo archivo', () {
      final nombres = lecturas.map((f) => f['archivo']).toList();
      expect(nombres.toSet().length, nombres.length);
    });

    test('se bajan por https', () {
      expect(datos['base'], startsWith('https://'));
    });

    test('dice quién las grabó', () {
      // Son voluntarios que leyeron esto gratis. Se nombra.
      expect(datos['credito'], contains('LibriVox'));
    });
  });

  group('bajar', () {
    test('guarda el archivo y después dice que ya está', () async {
      final dir = _carpeta();
      final descargas = _descargas(dir: dir);

      expect(await descargas.yaEsta('una.mp3'), isFalse);
      final quedo = await descargas.bajar('https://x.test/una.mp3', 'una.mp3');

      expect(quedo, isNotNull);
      expect(await descargas.yaEsta('una.mp3'), isTrue);
      expect(await quedo!.length(), 64);
    });

    test('lo que ya está no se vuelve a bajar', () async {
      final dir = _carpeta();
      final pedidos = <String>[];
      final descargas = _descargas(dir: dir, anotar: pedidos.add);

      await descargas.bajar('https://x.test/una.mp3', 'una.mp3');
      await descargas.bajar('https://x.test/una.mp3', 'una.mp3');

      // El que la bajó ya gastó sus datos una vez.
      expect(pedidos.length, 1);
    });

    test('si el servidor contesta mal no deja nada', () async {
      final dir = _carpeta();
      final descargas = _descargas(dir: dir, estado: 404);

      expect(
        await descargas.bajar('https://x.test/una.mp3', 'una.mp3'),
        isNull,
      );
      expect(await descargas.yaEsta('una.mp3'), isFalse);
    });

    test('si se corta la bajada no deja un archivo roto', () async {
      final dir = _carpeta();
      final descargas = _descargas(
        dir: dir,
        explota: const SocketException('sin señal'),
      );

      expect(
        await descargas.bajar('https://x.test/una.mp3', 'una.mp3'),
        isNull,
      );
      // Lo peor que podría pasar: que quede un mp3 a medias, que la próxima
      // vez se dé por bueno —ya existe— y no suene nunca.
      expect(await descargas.yaEsta('una.mp3'), isFalse);
    });

    test('una respuesta vacía tampoco cuenta como bajada', () async {
      final dir = _carpeta();
      final descargas = _descargas(dir: dir, cuerpo: const []);

      expect(
        await descargas.bajar('https://x.test/una.mp3', 'una.mp3'),
        isNull,
      );
      expect(await descargas.yaEsta('una.mp3'), isFalse);
    });

    test('borrar libera el lugar', () async {
      final dir = _carpeta();
      final descargas = _descargas(dir: dir);

      await descargas.bajar('https://x.test/una.mp3', 'una.mp3');
      expect(await descargas.cuantoOcupa(), 64);

      await descargas.borrar('una.mp3');
      expect(await descargas.yaEsta('una.mp3'), isFalse);
      expect(await descargas.cuantoOcupa(), 0);
    });
  });

  group('la pantalla', () {
    testWidgets('muestra las fábulas con su duración y su peso', (
      tester,
    ) async {
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
      );

      expect(find.text('La Cicala e la Formica'), findsOne);
      // Sin bajar se dice cuánto pesa: el que la toca gasta sus datos.
      expect(find.textContaining('KB'), findsWidgets);
    });

    testWidgets('no baja nada sola al abrir', (tester) async {
      final descargas = DescargasFalsas();
      await _abrir(
        tester,
        descargas: descargas,
        reproductor: ReproductorFalso(),
      );

      // Entrar a mirar la lista no tiene por qué gastar datos de nadie.
      expect(descargas.pedidas, isEmpty);
    });

    testWidgets('tocar una la abre para leer, sin gastar datos',
        (tester) async {
      // El texto viaja adentro del APK, así que leer no tiene por qué
      // costar nada. Antes el toque bajaba el mp3 primero y recién después
      // abría: sin señal no se podía ni leer.
      final descargas = DescargasFalsas();
      final reproductor = ReproductorFalso();
      await _abrir(tester, descargas: descargas, reproductor: reproductor);

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();

      expect(find.text('La Cicala che imprudente'), findsOne);
      expect(descargas.pedidas, isEmpty);
      expect(reproductor.andando, isFalse);
      // Y se dice cuánto costaría escucharla, que es la parte que sí gasta.
      expect(find.textContaining('todavía no está bajado'), findsOne);
    });

    testWidgets('«Escuchar» la baja y la pone a sonar', (tester) async {
      final descargas = DescargasFalsas();
      final reproductor = ReproductorFalso();
      await _abrir(tester, descargas: descargas, reproductor: reproductor);

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();

      expect(descargas.pedidas.length, 1);
      expect(descargas.pedidas.first, contains('favole_01_libro01'));
      expect(reproductor.andando, isTrue);
      // El título va a la notificación: es lo que se lee con el celular
      // bloqueado.
      expect(reproductor.elTitulo, 'La Cicala e la Formica');
    });

    testWidgets('la segunda vez no la vuelve a bajar', (tester) async {
      final descargas = DescargasFalsas();
      final reproductor = ReproductorFalso();
      await _abrir(tester, descargas: descargas, reproductor: reproductor);

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();
      // Volver a la lista y entrar de nuevo: el audio ya está, así que
      // vuelve a sonar sola sin pedir nada.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();

      // El que la bajó ya gastó sus datos una vez.
      expect(descargas.pedidas.length, 1);
      expect(reproductor.andando, isTrue);
    });

    testWidgets('desde la fábula se vuelve a la lista', (tester) async {
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
      );

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.text('La Cicala che imprudente'), findsNothing);
      expect(find.text('Il Corvo e la Volpe'), findsOne);
    });

    testWidgets('el botón de la fábula pausa y vuelve a poner', (tester) async {
      final reproductor = ReproductorFalso();
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: reproductor,
      );

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();
      expect(reproductor.andando, isTrue);

      await tester.tap(find.text('Pausar'));
      await tester.pumpAndSettle();
      expect(reproductor.andando, isFalse);

      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();
      expect(reproductor.andando, isTrue);
    });

    testWidgets('si no se pudo bajar lo dice y deja reintentar', (
      tester,
    ) async {
      // El error ahora vive donde se pidió el audio, que es adentro de la
      // fábula: tocarla sola no baja nada, así que no hay nada que falle.
      // Y lo que importa es que el texto quede igual —leer no dependía de
      // internet— y que el botón siga ahí para volver a intentar.
      await _abrir(
        tester,
        descargas: DescargasFalsas(sePuedeBajar: false),
        reproductor: ReproductorFalso(),
      );

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No se pudo escuchar'), findsOne);
      expect(find.text('La Cicala che imprudente'), findsOne);
      expect(find.text('Escuchar'), findsOne);
    });

    testWidgets('al salir pausa, pero no suelta el reproductor', (
      tester,
    ) async {
      final reproductor = ReproductorFalso();
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: reproductor,
      );
      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpAndSettle();

      expect(reproductor.andando, isFalse);
      // El reproductor es uno solo para toda la app: lo suelta main.dart.
      expect(reproductor.soltadas, 0);
    });

    testWidgets('dice quién las grabó', (tester) async {
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
      );

      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await tester.pumpAndSettle();

      expect(find.textContaining('LibriVox'), findsOne);
    });

    testWidgets('sin fábulas no se cae', (tester) async {
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
        catalogo: '{"version": 1, "lecturas": []}',
      );

      expect(find.textContaining('Todavía no hay fábulas'), findsOne);
    });
  });

  group('la traducción', () {
    /// Abre el capítulo con traducción y entra a leerlo.
    Future<void> entrar(
      WidgetTester tester, {
      Preferencias? preferencias,
    }) async {
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
        catalogo: _conTraduccion,
        clave: 'capitulos',
        preferencias: preferencias,
      );
      await tester.tap(find.text('1. Il messaggio'));
      await tester.pumpAndSettle();
    }

    testWidgets('va debajo de cada renglón, sin tener que pedirla',
        (tester) async {
      await entrar(tester);

      expect(find.text('Tuky è un cane.'), findsOne);
      expect(find.text('Tuky es un perro.'), findsOne);
      expect(find.text('Vive en Olbia.'), findsOne);
    });

    testWidgets('más chica que el italiano, para que no compita',
        (tester) async {
      await entrar(tester);

      final italiano = tester.widget<Text>(find.text('Tuky è un cane.'));
      final castellano = tester.widget<Text>(find.text('Tuky es un perro.'));
      expect(
        castellano.style!.fontSize,
        lessThan(italiano.style!.fontSize!),
      );
    });

    testWidgets('el interruptor la saca y la vuelve a poner', (tester) async {
      await entrar(tester);

      await tester.tap(find.text('Traducción'));
      await tester.pumpAndSettle();
      expect(find.text('Tuky es un perro.'), findsNothing);
      // El italiano queda, que es lo que se vino a leer.
      expect(find.text('Tuky è un cane.'), findsOne);

      await tester.tap(find.text('Traducción'));
      await tester.pumpAndSettle();
      expect(find.text('Tuky es un perro.'), findsOne);
    });

    testWidgets('sacarla queda guardada', (tester) async {
      final preferencias = _preferencias();
      await entrar(tester, preferencias: preferencias);

      await tester.tap(find.text('Traducción'));
      await tester.pumpAndSettle();

      expect(await preferencias.mostrarTraduccion(), isFalse);
    });

    testWidgets('arranca sacada si así quedó la última vez', (tester) async {
      await entrar(tester, preferencias: _preferencias(traduccion: false));

      expect(find.text('Tuky es un perro.'), findsNothing);
      expect(find.text('Tuky è un cane.'), findsOne);
    });

    testWidgets('donde el catálogo no la trae, no hay interruptor',
        (tester) async {
      // Pinocchio todavía no está traducido: un interruptor que no cambia
      // nada es peor que no tenerlo.
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: ReproductorFalso(),
        catalogo: _sinTraduccion,
        clave: 'capitulos',
      );
      await tester.tap(find.text('1. Il messaggio'));
      await tester.pumpAndSettle();

      expect(find.text('Tuky è un cane.'), findsOne);
      expect(find.text('Traducción'), findsNothing);
    });
  });

  group('los tiempos del texto', () {
    final datos = jsonDecode(_json) as Map<String, dynamic>;
    final lecturas = (datos['favole'] as List).cast<Map<String, dynamic>>();

    Lectura deLaLista(String parteDelTitulo) => Lectura.desdeJson(
      lecturas.firstWhere(
        (f) => (f['titulo'] as String).contains(parteDelTitulo),
      ),
    );

    test('la que está marcada sabe seguir el audio', () {
      expect(deLaLista('Lupo e il Cane').sigueElAudio, isTrue);
    });

    test('ahora las veintidós siguen el audio', () {
      // Antes había una sola marcada a mano. Las otras veintiuna las alineó
      // scripts/alinear_favole.py y ya no queda ninguna con el texto quieto.
      for (final mapa in lecturas) {
        expect(
          Lectura.desdeJson(mapa).sigueElAudio,
          isTrue,
          reason: mapa['titulo'] as String,
        );
      }
    });

    test('una sin marcar no finge que sigue el audio', () {
      // Mostrar el renglón equivocado iluminado sería peor que no iluminar
      // ninguno, así que la que no tiene tiempos lo dice.
      final sinMarcar = Lectura.desdeJson({
        'id': 'x',
        'titulo': 'Sin marcar',
        'archivo': 'x.mp3',
        'segundos': 60,
        'bytes': 1000,
        'renglones': [
          {'t': 'Un renglón'},
          {'t': 'y otro'},
        ],
      });
      expect(sinMarcar.sigueElAudio, isFalse);
      expect(sinMarcar.cualSuena(const Duration(seconds: 10)), -1);
      expect(sinMarcar.dondeEmpiezaDeVerdad, isNull);
      expect(sinMarcar.tituloSuenaEn(const Duration(seconds: 10)), isFalse);
    });

    group('el título leído', () {
      // En Pinocchio el lector dice "Capitolo primo" y después el título
      // entero, y recién a los cuarenta y un segundos empieza el cuento.
      // La app saltaba directo al cuento para ahorrar la presentación de
      // LibriVox, y de paso se salteaba el título: quedaba escrito arriba
      // en negrita sin que se oyera nunca.
      Lectura conTitulo({double? desde, double? hasta}) => Lectura.desdeJson({
        'id': 'x',
        'titulo': '1. Come andò che maestro Ciliegia',
        'archivo': 'x.mp3',
        'segundos': 335,
        'bytes': 1000,
        'tituloDesde': ?desde,
        'tituloHasta': ?hasta,
        'renglones': [
          {'t': 'C’era una volta', 'desde': 41.26, 'hasta': 43.66},
        ],
      });

      test('se empieza por el título y no por el cuento', () {
        final lectura = conTitulo(desde: 33, hasta: 41.26);
        // Cuatro segundos antes del 33. El alineado marca el título tarde
        // porque el título sale del índice y el lector lee el del capítulo,
        // que no siempre dice lo mismo: el 2 tiene "Maestro Ciliegia"
        // contra "Mastro Ciliegia" y pierde la primera palabra. Medido, el
        // retraso llega a 2,54 segundos en el capítulo 33.
        expect(lectura.dondeEmpiezaDeVerdad, const Duration(seconds: 29));
      });

      test('el aire alcanza para los tres capítulos medidos', () {
        // Las únicas tres mediciones de verdad que hay: Matías transcribió
        // esos capítulos con un reconocedor de voz y ahí se ve en qué
        // segundo el lector empieza el título. Contra eso se sabe cuánto
        // tarde lo marca el alineado.
        //
        // Esto no es una comprobación de estilo: con dos segundos y medio
        // de aire el capítulo 33 arrancaba cuatro centésimas tarde y se
        // comía el principio del título. Si alguien baja el aire, acá se
        // entera.
        // Capítulo, lo que dice el alineado, cuándo empieza de verdad.
        const medidos = <(int, double, double)>[
          (1, 33.0, 32.22),
          (2, 34.6, 32.68),
          (33, 32.78, 30.24),
        ];
        for (final (capitulo, segunElAlineado, deVerdad) in medidos) {
          final lectura = conTitulo(
            desde: segunElAlineado,
            hasta: segunElAlineado + 8,
          );
          final arranca = lectura.dondeEmpiezaDeVerdad!.inMilliseconds / 1000;
          expect(
            arranca,
            lessThanOrEqualTo(deVerdad),
            reason:
                'capítulo $capitulo: se arranca en $arranca y el '
                'título empieza en $deVerdad',
          );
        }
      });

      test('nunca antes del principio del archivo', () {
        expect(
          conTitulo(desde: 0.2, hasta: 3).dondeEmpiezaDeVerdad,
          Duration.zero,
        );
      });

      test('sin título leído, se empieza por el primer renglón', () {
        // Las fábulas son así: el lector no lee el título.
        expect(
          conTitulo().dondeEmpiezaDeVerdad,
          const Duration(milliseconds: 41260),
        );
      });

      test('sabe cuándo se está leyendo', () {
        final lectura = conTitulo(desde: 33, hasta: 41.26);
        expect(lectura.tituloSuenaEn(const Duration(seconds: 32)), isFalse);
        expect(lectura.tituloSuenaEn(const Duration(seconds: 35)), isTrue);
        // Justo cuando arranca el primer renglón ya no: si no, se verían
        // dos cosas pintadas a la vez.
        expect(
          lectura.tituloSuenaEn(const Duration(milliseconds: 41260)),
          isFalse,
        );
        expect(lectura.tituloSuenaEn(const Duration(seconds: 50)), isFalse);
      });
    });

    testWidgets('sabe qué renglón suena en cada momento', (tester) async {
      final lectura = deLaLista('Lupo e il Cane');

      // Antes del primer verso está la presentación de LibriVox.
      expect(lectura.cualSuena(const Duration(seconds: 5)), -1);
      expect(lectura.cualSuena(const Duration(seconds: 16)), 0);
      expect(lectura.cualSuena(const Duration(seconds: 23)), 2);
      // Y al final, el cierre.
      expect(lectura.cualSuena(const Duration(seconds: 145)), -1);
    });

    test('los tiempos van en orden y caben en el audio', () {
      for (final mapa in lecturas) {
        final lectura = Lectura.desdeJson(mapa);
        if (!lectura.sigueElAudio) continue;
        var antes = Duration.zero;
        for (final renglon in lectura.renglones) {
          final desde = renglon.desde;
          if (desde == null) continue;
          expect(
            desde,
            greaterThanOrEqualTo(antes),
            reason: '${lectura.titulo}: "${renglon.texto}" va para atrás',
          );
          expect(
            desde.inSeconds,
            lessThanOrEqualTo(lectura.segundos),
            reason: '${lectura.titulo}: "${renglon.texto}" se pasa del fin',
          );
          antes = desde;
        }
      }
    });

    testWidgets(
      'arranca donde arranca la fábula, no donde arranca el archivo',
      (tester) async {
        // Antes del primer verso va la presentación de LibriVox: en una fábula
        // de minuto y medio son dieciséis segundos de espera.
        final reproductor = ReproductorFalso();
        await _abrir(
          tester,
          descargas: DescargasFalsas(),
          reproductor: reproductor,
        );

        await tester.tap(find.text('Il Lupo e il Cane'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Escuchar'));
        await tester.pumpAndSettle();

        expect(reproductor.donde, const Duration(seconds: 16));
      },
    );

    testWidgets('cada una se saltea su propia presentación', (tester) async {
      // No es un número fijo: la de Il Lupo e il Cane dura 16 segundos y la
      // de La Cicala e la Formica, treinta. Medio minuto de "registrato per
      // LibriVox.org da..." antes de un poema de dos minutos.
      final reproductor = ReproductorFalso();
      await _abrir(
        tester,
        descargas: DescargasFalsas(),
        reproductor: reproductor,
      );

      await tester.tap(find.text('La Cicala e la Formica'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Escuchar'));
      await tester.pumpAndSettle();

      expect(reproductor.donde, const Duration(milliseconds: 30060));
    });
  });
}
