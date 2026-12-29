// Banco de pruebas para VER una pantalla sin compilar el APK.
//
// Dibuja la pantalla al tamaño real del celular y la guarda como PNG, así se
// puede mirar un cambio de diseño en segundos en vez de esperar quince
// minutos a que la CI arme el APK.
//
// Se corre a mano:  flutter test test/mirar.dart
// Las imágenes quedan en  /tmp/pantallas/.
//
// No forma parte de la suite: no verifica nada, solo dibuja.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/repositorio_particelle.dart';
import 'package:tukyliano/constantes.dart';
import 'package:tukyliano/datos/invitacion.dart';
import 'package:tukyliano/pantallas/pantalla_particella.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/datos/repositorio_frases.dart';
import 'package:tukyliano/datos/descargas.dart';
import 'package:tukyliano/datos/repositorio_lecturas.dart';
import 'package:tukyliano/datos/repositorio_percorso.dart';
import 'package:tukyliano/ia/chat.dart';
import 'package:tukyliano/ia/servidor.dart';
import 'package:tukyliano/modelos/verbo.dart';
import 'package:tukyliano/pantallas/pantalla_chat.dart';
import 'package:tukyliano/pantallas/pantalla_ciudad.dart';
import 'package:tukyliano/pantallas/pantalla_album.dart';
import 'package:tukyliano/pantallas/pantalla_mapa.dart';
import 'package:tukyliano/pantallas/pantalla_frases.dart';
import 'package:tukyliano/logica/leccion.dart';
import 'package:tukyliano/modelos/percorso.dart';
import 'package:tukyliano/pantallas/pantalla_leccion.dart';
import 'package:tukyliano/pantallas/pantalla_biblioteca.dart';
import 'package:tukyliano/pantallas/pantalla_lecturas.dart';
import 'package:tukyliano/datos/repositorio_audio_racconti.dart';
import 'package:tukyliano/datos/repositorio_podcast.dart';
import 'package:tukyliano/datos/repositorio_racconti.dart';
import 'package:tukyliano/pantallas/pantalla_racconti.dart';
import 'package:tukyliano/pantallas/pantalla_radio.dart';
import 'package:tukyliano/tema.dart';

import 'descargas_falsas.dart';
import 'util_pantalla.dart';
import 'reproductor_falso.dart';
import 'voz_falsa.dart';

/// Sin esto el texto sale como cajas negras y los íconos no aparecen: el
/// entorno de tests no trae fuentes. Las saca del propio SDK de Flutter.
Future<void> cargarFuentes() async {
  // La carpeta de fuentes cuelga del SDK, y el SDK se encuentra subiendo desde
  // el dart que está corriendo. Cuántos escalones hay que subir cambia según
  // cómo esté instalado Flutter, así que se sube hasta encontrarla en vez de
  // contar carpetas.
  Directory? donde;
  var actual = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final prueba = Directory('${actual.path}/artifacts/material_fonts');
    if (prueba.existsSync()) {
      donde = prueba;
      break;
    }
    if (actual.parent.path == actual.path) break;
    actual = actual.parent;
  }
  if (donde == null) {
    throw StateError('no encontré las fuentes del SDK de Flutter');
  }

  final fuentes = {
    'Roboto': [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Black.ttf',
    ],
    'MaterialIcons': ['MaterialIcons-Regular.otf'],
  };

  for (final entrada in fuentes.entries) {
    final cargador = FontLoader(entrada.key);
    for (final nombre in entrada.value) {
      final archivo = File('${donde.path}/$nombre');
      if (!archivo.existsSync()) continue;
      cargador.addFont(
        Future.value(ByteData.view(archivo.readAsBytesSync().buffer)),
      );
    }
    await cargador.load();
  }
}

/// El Poco F7 de Matías: 395 x 855 puntos, con la barra de estado arriba y la
/// de gestos abajo.
const double _ancho = 395;
const double _alto = 855;
const double _escala = 3;

Future<void> dibujar(
  WidgetTester tester,
  String nombre,
  Widget pantalla, {

  /// Para mirar la misma pantalla en un celular más chico o más bajo. Sale
  /// de las variables ANCHO y ALTO.
  double? ancho,
  double? alto,

  /// Para sacar la foto con la pantalla ya usada —una charla empezada, por
  /// ejemplo— en vez de recién abierta.
  Future<void> Function(WidgetTester)? despuesDeAbrir,
}) async {
  final clave = GlobalKey();

  final w = ancho ?? double.parse(Platform.environment['ANCHO'] ?? '$_ancho');
  final h = alto ?? double.parse(Platform.environment['ALTO'] ?? '$_alto');

  tester.view
    ..physicalSize = Size(w * _escala, h * _escala)
    ..devicePixelRatio = _escala
    ..padding = const FakeViewPadding(top: 102, bottom: 60);

  // El tamaño de letra que eligió el dueño del celular. Vale 1 salvo que se
  // pida otra cosa, que es como se dibujó siempre; pero Android deja subirlo
  // hasta 1,3 o más, y ahí es donde se rompen los altos fijos. Sin poder
  // moverlo, un recorte que el alumno ve todos los días es invisible acá.
  final letra = double.parse(Platform.environment['LETRA'] ?? '1');

  await tester.pumpWidget(
    RepaintBoundary(
      key: clave,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: Tema.datos,
        home: Builder(
          builder: (contexto) => MediaQuery(
            data: MediaQuery.of(
              contexto,
            ).copyWith(textScaler: TextScaler.linear(letra)),
            child: pantalla,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // Las imágenes no aparecen solas en una foto de test: decodificar un PNG
  // es trabajo de verdad y el reloj falso de los tests no lo deja correr.
  // runAsync suelta el reloj un instante, que es lo que necesitan para
  // terminar. Sin esto el mapa salía en blanco.
  Future<void> cargarLasImagenes() async {
    await tester.runAsync(() async {
      for (final elemento in tester.widgetList<Image>(find.byType(Image))) {
        await precacheImage(
          elemento.image,
          tester.element(find.byWidget(elemento)),
        );
      }
    });
    await tester.pumpAndSettle();
  }

  await cargarLasImagenes();

  if (despuesDeAbrir != null) {
    await despuesDeAbrir(tester);
    await tester.pumpAndSettle();
    // Otra vez: las que recién aparecen después de tocar algo —los
    // cuadros de un cuento, que están adentro— no existían en la primera
    // vuelta. El cuento de Olbia salía sin un solo dibujo.
    await cargarLasImagenes();
  }

  final limite =
      clave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final imagen = await limite.toImage(pixelRatio: _escala);
  final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
  // Sin esto el test termina de dibujar pero no termina nunca: la imagen queda
  // viva y el banco de pruebas se queda esperándola.
  imagen.dispose();

  final carpeta = Directory('/tmp/pantallas')..createSync(recursive: true);
  File(
    '${carpeta.path}/$nombre.png',
  ).writeAsBytesSync(bytes!.buffer.asUint8List());
  // ignore: avoid_print
  print('>>> /tmp/pantallas/$nombre.png');

  tester.view.reset();
}

/// Un progreso parecido al que tiene el celular de Matías: nivel 1 arrancado
/// y cuatro de los últimos siete días practicados.
///
/// Se arma escribiendo el archivo que la app escribiría, así pasa por el mismo
/// camino de carga que en el celular.
Future<Progreso> progresoDeMentira({
  int aciertos = 18,
  List<int> diasAtras = const [0, 1, 3, 5],
}) async {
  final hoy = DateTime.now();
  String comoTexto(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  final carpeta = Directory('/tmp/pantallas/progreso')
    ..createSync(recursive: true);
  File('${carpeta.path}/$archivoProgreso').writeAsStringSync(
    jsonEncode({
      'aciertos': aciertos,
      'dias': [
        for (final atras in diasAtras)
          comoTexto(hoy.subtract(Duration(days: atras))),
      ],
    }),
  );

  final p = Progreso(carpeta: () async => carpeta);
  await p.cargar();
  return p;
}

/// Un progreso con [cuantas] lecciones hechas, para mirar la barra de
/// abajo del mapa.
///
/// Las lecciones se hacen sobre [camino], en orden, porque el renglón de
/// abajo nombra la que sigue: con lecciones inventadas el renglón decía
/// siempre la primera de Olbia, y la captura mentía sobre lo único que
/// había que mirar.
///
/// Con LECCIONES=13 se hacen esas trece en vez de [cuantas], que es la
/// forma de pararse justo antes de una lección en particular: sirve para
/// mirar el renglón con el título más largo del camino, que es el que
/// puede no entrar.
///
/// Con RACHA=5 la mitad izquierda muestra cinco días seguidos y la semana
/// llena hasta ahí. Sin RACHA quedan los cuatro días salteados de
/// [progresoDeMentira], que tienen el hueco del medio y son los que hay
/// que mirar para juzgar la semana dibujada.
Future<Progreso> progresoConLecciones(int cuantas, List<Ciudad> camino) async {
  final racha = int.tryParse(Platform.environment['RACHA'] ?? '');
  final progreso = await progresoDeMentira(
    diasAtras: racha == null
        ? const [0, 1, 3, 5]
        : [for (var atras = 0; atras < racha; atras++) atras],
  );
  final todas = [
    for (final ciudad in camino)
      for (final leccion in ciudad.lecciones) leccion.id,
  ];
  final hasta =
      int.tryParse(Platform.environment['LECCIONES'] ?? '') ?? cuantas;
  // Con ERRORES=2 todas las lecciones se dan por hechas con dos errores,
  // que es como se mira la ciudad con dos estrellas en vez de tres. Sin
  // ERRORES salen perfectas. Con ERRORES=-1 no se anota nota ninguna,
  // que es el caso del que ya tenía la app antes de las estrellas: la
  // ciudad queda terminada y sin estrellas.
  final errores = int.tryParse(Platform.environment['ERRORES'] ?? '') ?? 0;
  for (var i = 0; i < hasta && i < todas.length; i++) {
    progreso.termino(todas[i], errores: errores < 0 ? null : errores);
  }
  return progreso;
}

/// El armazón que pone main.dart alrededor de cualquier pantalla.
Widget comoEnLaApp(Widget pantalla) => Scaffold(
  body: SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(children: [Expanded(child: pantalla)]),
    ),
  ),
);

/// El catálogo de verdad, pero leído del disco y no del paquete de la app.
///
/// Bajo el reloj falso de los tests de widget, leer un asset con rootBundle
/// no termina nunca: la pantalla se queda cargando y la foto sale en blanco.
/// Se lee el mismo archivo con dart:io, que sí contesta.
RepositorioLecturas _elCatalogoDeVerdad({
  String archivo = 'assets/favole.json',
  String clave = 'favole',
}) => RepositorioLecturas(
  leerAsset: (cual) async => File(cual).readAsStringSync(),
  archivo: archivo,
  clave: clave,
);

/// Un diccionario chiquito. El de verdad son 770 KB y para una foto no hace
/// falta: leerlo entero acá hace que la pantalla no termine de cargar nunca.
/// Descargas de mentira para la foto: con las tres primeras ya bajadas, que
/// es como se ve la pantalla después de usarla un rato.
DescargasFalsas _descargasDeMentira() => DescargasFalsas(
  yaBajadas: const {
    'favole_01_libro01_lafontaine_64kb.mp3',
    'favole_02_libro01_lafontaine_64kb.mp3',
    'favole_03_libro01_lafontaine_64kb.mp3',
    'favole_05_libro01_lafontaine_64kb.mp3',
  },
);

/// Lo justo para que la pantalla de frases tenga algo que preguntar.
final _unVerbo = DatosVerbos.desdeJson(
  jsonDecode('''
  {"verbos": {"dovere": {"traduccion": "deber", "tiempos": {
    "passato": {"loro": {"italiano": "hanno dovuto",
                         "espanol": "ellos tuvieron que"}}
  }}}}
''')
      as Map<String, dynamic>,
);

/// La frase de la foto, que es larga a propósito: es la que se cortaba.
RepositorioFrases _laFraseLarga() => RepositorioFrases(
  leerAsset: (_) async => '''
        {"frases": [
          {"verbo": "dovere", "tiempo": "passato", "persona": "loro",
           "espanol": "Los chicos tuvieron que estudiar",
           "italiano": "I bambini hanno dovuto studiare",
           "pista": "chicos = bambini"}
        ]}
      ''',
  cliente: MockClient((_) async => http.Response('', 404)),
  carpeta: () async => null,
);

/// Un barista de mentira que contesta la escena entera, para la foto.
Servidor _baristaDeMentira() {
  const dice = [
    'Hai scritto: yo querer un café\n'
        'Volevi dire: Vorrei un caffè\n\nEcco a te.',
    'Un euro e cinquanta.',
    'Ecco il resto. Arrivederci!\nFINE',
  ];
  var cual = 0;
  return Servidor(
    url: 'https://de-mentira',
    cliente: MockClient(
      (_) async => http.Response(
        jsonEncode({'texto': dice[cual++ % dice.length]}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    ),
  );
}

void main() {
  setUpAll(cargarFuentes);

  // Una pantalla por corrida: en este contenedor sin pantalla de verdad, una
  // vez que se sacó la foto el motor no vuelve a dibujar. Cuál se dibuja lo
  // dice la variable MIRAR:
  //
  //   MIRAR=charla flutter test test/mirar.dart
  testWidgets('dibujar', (tester) async {
    final cual = Platform.environment['MIRAR'] ?? 'inicio';

    switch (cual) {
      case 'inicio':
        // El inicio ES el mapa desde que el camino pasó al frente.
        // Con LECCIONES y RACHA se mira la barra de abajo en otros
        // estados: la de la izquierda cambia la racha y la semana, la de
        // la derecha el renglón que nombra la lección que toca.
        final deEntrada = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await deEntrada.cargar();
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaMapa(
              ciudades: deEntrada.camino.ciudades,
              progreso: await progresoConLecciones(
                6,
                deEntrada.camino.ciudades,
              ),
              alElegir: (_) {},
              alIrA: (_) {},
            ),
          ),
        );

      case 'album':
        final conAlbum = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await conAlbum.cargar();
        // Cinco lecciones hechas: dos fotos abiertas y tres tapadas, que
        // es lo que hay que mirar —el álbum lleno no muestra el hueco, y
        // el vacío no muestra la foto—.
        // Con HECHAS se mira otro momento del álbum: vacío, lleno, o el
        // de la mitad, que es el que muestra las dos cosas a la vez.
        final cuantas = int.tryParse(Platform.environment['HECHAS'] ?? '') ?? 5;
        final aMitad = await progresoDeMentira();
        for (var i = 1; i <= cuantas; i++) {
          aMitad.termino('olbia-$i');
          aMitad.termino('cagliari-$i');
          aMitad.termino('palermo-$i');
        }
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaAlbum(
              ciudades: conAlbum.camino.ciudades,
              progreso: aMitad,
              alVolver: () {},
            ),
          ),
          // Con ABAJO se mira el final de la lista, que es donde están
          // las fotos de la segunda ciudad.
          despuesDeAbrir: Platform.environment['ABAJO'] == null
              ? null
              : (t) async {
                  await t.drag(find.byType(GridView), const Offset(0, -1100));
                  await t.pumpAndSettle();
                },
        );

      case 'inicio-olbia-hecha':
        final hecha = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await hecha.cargar();
        final conOlbia = await progresoDeMentira();
        for (var i = 1; i <= 10; i++) {
          conOlbia.termino('olbia-$i');
        }
        conOlbia.termino('olbia-prueba');
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaMapa(
              ciudades: hecha.camino.ciudades,
              progreso: conOlbia,
              alElegir: (_) {},
              alIrA: (_) {},
            ),
          ),
        );

      case 'radio':
        await dibujar(
          tester,
          cual,
          comoEnLaApp(PantallaRadio(reproductor: ReproductorFalso())),
        );

      case 'radio-sonando':
        await dibujar(
          tester,
          cual,
          comoEnLaApp(PantallaRadio(reproductor: ReproductorFalso())),
          despuesDeAbrir: (t) async {
            await t.tap(find.byIcon(Icons.play_arrow));
            await t.pumpAndSettle();
          },
        );

      // La sección Escuchar, por dentro: la lista de capítulos de una
      // lectura. Con CATALOGO se elige cuál —ferrante, pinocchio o
      // favole—; por defecto la novela, que es la que se agregó última.
      //
      // Se dibuja PantallaLecturas y no PantallaEscuchar porque ésta se
      // arma el repositorio sola, con rootBundle, y bajo el reloj falso
      // leer del bundle no termina nunca: la captura queda colgada.
      case 'escuchar':
        final cual = Platform.environment['CATALOGO'] ?? 'ferrante';
        await dibujar(
          tester,
          'escuchar',
          comoEnLaApp(
            PantallaLecturas(
              repositorio: RepositorioLecturas(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
                archivo: 'assets/$cual.json',
                clave: cual == 'favole' ? 'favole' : 'capitulos',
              ),
              reproductor: ReproductorFalso(),
              // Sin esto la captura se cuelga: Descargas usa
              // path_provider, que bajo el reloj falso no contesta ni
              // falla, se queda. Es la misma trampa de Invitacion.
              descargas: DescargasEnElCelular(carpeta: () async => null),
            ),
          ),
        );

      // Un dibujo de la novela de Tuky en su escena: el capítulo 8 con el
      // reloj puesto en el segundo 65, que es donde Ferri explica de qué
      // datos se alimenta NORA. Para ver que el dibujo entra entero y cae
      // arriba de la frase que ilustra, no en cualquier lado.
      case 'tuky-dibujo':
        final reloj = ReproductorFalso();
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaLecturas(
              repositorio: RepositorioLecturas(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
                archivo: 'assets/tuky.json',
                clave: 'capitulos',
              ),
              reproductor: reloj,
              // Con el capítulo 8 ya bajado: si no, tocarlo lo manda a
              // descargar en vez de abrirlo y no se ve ningún dibujo.
              descargas: DescargasFalsas(yaBajadas: const {'tuky-08.mp3'}),
            ),
          ),
          despuesDeAbrir: (t) async {
            await t.tap(find.textContaining('Il treno fermo'));
            await t.pumpAndSettle();
            reloj.correrA(const Duration(seconds: 65));
            await t.pumpAndSettle();
          },
        );

      // La lista de cuentos: con el de Olbia cerrado, y el mismo cuento
      // abierto con sus cuadros. Es lo que hay que mirar de los racconti
      // del camino, que son el premio de la ciudad.
      // La Biblioteca entera, con su fila de pastillas: es lo que reemplazó
      // a los dos botones del mapa, así que lo que hay que mirar es que las
      // seis entren y que abra en Racconti.
      case 'biblioteca':
        final elCamino = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await elCamino.cargar();
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaBiblioteca(
              reproductor: ReproductorFalso(),
              voz: VozFalsa(),
              repositorioRacconti: RepositorioRacconti(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
                cliente: MockClient((_) async => http.Response('', 404)),
                carpeta: () async => null,
              ),
              repositorioPodcast: RepositorioPodcast(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
              ),
              repositorioFavole: RepositorioLecturas(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
                archivo: 'assets/favole.json',
                clave: 'favole',
              ),
              // Los del viaje salen del camino, igual que en la app.
              delViaje: {
                for (final ciudad in elCamino.camino.ciudades)
                  if (ciudad.racconto.isNotEmpty)
                    ciudad.racconto: ciudad.nombre,
              },
              bloqueados: {
                for (final ciudad in elCamino.camino.ciudades)
                  if (ciudad.racconto.isNotEmpty)
                    ciudad.racconto:
                        'Se abre al pasar la prueba de ${ciudad.nombre}',
              },
            ),
          ),
        );

      case 'racconti':
      case 'racconti-abierto':
        // Con CUENTO se abre el de otra ciudad; por defecto, el de Olbia.
        // FOTO es el nombre de los dibujos, que no siempre es el de la
        // ciudad: el de Napoli salió del catálogo y los suyos son
        // "pizza".
        final deQuien = Platform.environment['CUENTO'] ?? 'olbia';
        final losDibujos = Platform.environment['FOTO'] ?? deQuien;
        final progreso = Progreso(carpeta: () async => null);
        if (cual == 'racconti-abierto') progreso.termino('$deQuien-prueba');
        // Los cerrados se calculan como en la app y no a mano: así la
        // foto no miente cuando una ciudad nueva reclama su cuento.
        // Estaban escritos a mano y por eso Palermo apareció abierto.
        final elCamino = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await elCamino.cargar();
        final cerrados = <String, String>{
          for (final ciudad in elCamino.camino.ciudades)
            if (ciudad.racconto.isNotEmpty &&
                !progreso.hizo('${ciudad.id}-prueba'))
              ciudad.racconto: 'Se abre al pasar la prueba de ${ciudad.nombre}',
        };
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaRacconti(
              repositorio: RepositorioRacconti(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
                cliente: MockClient((_) async => http.Response('', 404)),
                carpeta: () async => null,
              ),
              voz: VozFalsa(),
              // Con la grabación de verdad: es lo que hace que el cuento
              // abra sonando y se marque el renglón que suena, y sin ella
              // la foto mostraba la pantalla de respaldo.
              reproductor: ReproductorFalso(),
              audios: RepositorioAudioRacconti(
                leerAsset: (ruta) async => File(ruta).readAsStringSync(),
              ),
              bloqueados: cerrados,
            ),
          ),
          despuesDeAbrir: (t) async {
            if (cual != 'racconti-abierto') return;
            // Abierto, el cuento se muestra con su tapa y nada de texto
            // al lado: hay que tocar la foto, no el título.
            final laTapa = find.byWidgetPredicate(
              (w) =>
                  w is Image &&
                  w.image is AssetImage &&
                  (w.image as AssetImage).assetName ==
                      'assets/racconti/$losDibujos-portada.jpg',
            );
            // Si el cuento está abajo en la lista hay que bajar primero:
            // tocar lo que no se ve no abre nada y la foto sale igual,
            // mostrando la lista como si no hubiera pasado nada.
            await t.scrollUntilVisible(laTapa, 200);
            await t.ensureVisible(laTapa);
            await t.pumpAndSettle();
            await t.tap(laTapa);
            await t.pumpAndSettle();
          },
        );

      case 'una-lectura':
        // La del lobo, que es la que tiene los tiempos marcados, con el
        // reloj puesto en medio de un verso: así se ve el renglón iluminado,
        // que es lo que hay que mirar.
        final reproductor = ReproductorFalso();
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaLecturas(
              repositorio: _elCatalogoDeVerdad(),
              descargas: _descargasDeMentira(),
              reproductor: reproductor,
            ),
          ),
          despuesDeAbrir: (t) async {
            await t.tap(find.text('Il Lupo e il Cane'));
            await t.pumpAndSettle();
            reproductor.correrA(const Duration(seconds: 28));
            await t.pumpAndSettle();
          },
        );

      case 'lecturas':
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaLecturas(
              repositorio: _elCatalogoDeVerdad(),
              descargas: _descargasDeMentira(),
              reproductor: ReproductorFalso(),
            ),
          ),
        );

      case 'pinocchio':
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaLecturas(
              repositorio: _elCatalogoDeVerdad(
                archivo: 'assets/pinocchio.json',
                clave: 'capitulos',
              ),
              descargas: _descargasDeMentira(),
              reproductor: ReproductorFalso(),
            ),
          ),
        );

      case 'pinocchio-titulo':
        // El capítulo 1 con el reloj puesto mientras el lector lee el
        // título: así se ve que el título es la primera línea del texto y
        // se pinta como cualquier renglón, en vez de estar clavado arriba.
        final conTitulo = ReproductorFalso();
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaLecturas(
              repositorio: _elCatalogoDeVerdad(
                archivo: 'assets/pinocchio.json',
                clave: 'capitulos',
              ),
              descargas: _descargasDeMentira(),
              reproductor: conTitulo,
            ),
          ),
          despuesDeAbrir: (t) async {
            await t.tap(find.textContaining('Come andò che maestro Ciliegia'));
            await t.pumpAndSettle();
            conTitulo.correrA(const Duration(seconds: 36));
            await t.pumpAndSettle();
          },
        );

      case 'frases':
        // Con la frase larga que Matías mandó en la foto: 'Los chicos
        // tuvieron que estudiar' no entra en un renglón, y con la letra
        // grande del celular el segundo se cortaba a la mitad.
        //
        // LETRA sube el tamaño de letra del sistema, que es lo que hay que
        // mirar: con LETRA=1 no se rompe nada y por eso nunca lo vi.
        //
        //   MIRAR=frases LETRA=1.3 flutter test test/mirar.dart
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaFrases(
              verbos: _unVerbo.verbos.values.toList(),
              tiempos: const ['passato'],
              frasesLocales: _laFraseLarga(),
              azar: Random(1),
            ),
          ),
        );

      case 'particella':
        // Las secciones Ci y Ne de Gramática, que usan la misma pantalla.
        // Con PARTICELLA=ne se mira la otra.
        //
        //   MIRAR=particella PARTICELLA=ne flutter test test/mirar.dart
        final cualParticula = Platform.environment['PARTICELLA'] ?? 'ci';
        final esNe = cualParticula == 'ne';
        final deParticelle = RepositorioParticelle(
          asset: esNe ? assetNe : assetCi,
          urlRemoto: 'https://ejemplo.invalido/no-existe.json',
          archivoLocal: 'no-se-guarda.json',
          leerAsset: (ruta) async => File(ruta).readAsStringSync(),
          cliente: MockClient((_) async => http.Response('', 404)),
          carpeta: () async => null,
        );
        await deParticelle.cargar();
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaParticella(
              repositorio: deParticelle,
              tituloAyuda: esNe ? 'Cómo se usa el «ne»' : 'Cómo se usa el «ci»',
              ayuda: esNe ? ayudaDelNe : ayudaDelCi,
              etiquetaEscribir: esNe
                  ? 'Escribí en italiano, con el ne'
                  : 'Escribí en italiano, con el ci',
            ),
          ),
        );

      case 'mapa':
        final mapa = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await mapa.cargar();
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaMapa(
              ciudades: mapa.camino.ciudades,
              progreso: Progreso(carpeta: () async => null),
              alElegir: (_) {},
              // Con alIrA para que salgan las herramientas del costado: sin
              // él no se dibujan, y entonces la foto del mapa no mostraba
              // justo lo que más cambia.
              alIrA: (_) {},
            ),
          ),
        );

      case 'ciudad':
        // Con las dos primeras hechas, que es como se ve a mitad de
        // camino. Recién abierta sólo se vería la primera encendida.
        // Con CIUDAD se mira otra; por defecto, la primera del camino.
        final camino = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await camino.cargar();
        final cualCiudadVer = Platform.environment['CIUDAD'] ?? '';
        final laCiudad = camino.camino.ciudades.firstWhere(
          (c) => c.id == cualCiudadVer,
          orElse: () => camino.camino.ciudades.first,
        );
        final avance = Progreso(carpeta: () async => null)
          ..termino(laCiudad.lecciones[0].id)
          ..termino(laCiudad.lecciones[1].id);
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaCiudad(
              ciudad: laCiudad,
              progreso: avance,
              alVolver: () {},
              alEmpezar: (_) {},
              alIrA: (_) {},
            ),
          ),
        );

      // Los tres pasos de una lección: mostrar, elegir, armar.
      //
      // Para llegar al tercero hay que contestar los anteriores: tocar el
      // botón a ciegas se frena en la primera pregunta, con Comprobar
      // apagado. Así que el banco juega la lección igual que el alumno,
      // con la misma semilla que la pantalla.
      case 'leccion':
      case 'leccion-elegir':
      case 'leccion-armar':
      case 'leccion-final':
      case 'leccion-dialogo':
      case 'leccion-relacionar':
        final conLecciones = RepositorioPercorso(
          leerAsset: (_) async =>
              File('assets/percorso.json').readAsStringSync(),
        );
        await conLecciones.cargar();
        // Con CIUDAD se mira una lección de otra ciudad del camino.
        final cualCiudad = Platform.environment['CIUDAD'] ?? '';
        final ciudad = conLecciones.camino.ciudades.firstWhere(
          (c) => c.id == cualCiudad,
          orElse: () => conLecciones.camino.ciudades.first,
        );
        // La lección que se mira: la primera de Olbia para los pasos de
        // enseñar, y la cuarta —la del diálogo— para el diálogo.
        final cual1 = cual == 'leccion-dialogo'
            ? ciudad.lecciones[3]
            : ciudad.lecciones.first;
        final antes = cual == 'leccion-dialogo'
            ? ciudad.lecciones.sublist(0, 3)
            : const <Leccion>[];
        final guion = pasosDe(cual1, antes: antes, azar: Random(7));
        // Hasta dónde jugar: el primero que sea de la clase que se quiere
        // mirar, y para el final, la lección entera.
        final hasta = switch (cual) {
          'leccion-elegir' => guion.indexWhere((p) => p is ElegirTraduccion),
          'leccion-armar' => guion.indexWhere((p) => p is ArmarLaFrase),
          'leccion-relacionar' => guion.indexWhere((p) => p is Relacionar),
          'leccion-dialogo' => guion.indexWhere((p) => p is MostrarDialogo),
          'leccion-final' => guion.length,
          _ => 0,
        };
        await dibujar(
          tester,
          cual,
          Scaffold(
            body: PantallaLeccion(
              leccion: cual1,
              antes: antes,
              voz: VozFalsa(),
              azar: Random(7),
              alSalir: () {},
              alTerminar: (_) {},
            ),
          ),
          despuesDeAbrir: (tester) async {
            await jugarHasta(tester, guion, hasta);
          },
        );

      case 'pedir-codigo':
        // El chat cuando el servidor pide el código de invitación: en vez
        // de un cartel muerto, abajo aparece dónde escribirlo.
        //
        //   MIRAR=pedir-codigo flutter test test/mirar.dart
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaChat(
              voz: VozFalsa(),
              invitacion: Invitacion(carpeta: () async => null),
              servidor: Servidor(
                url: 'https://servidor-de-mentira',
                cliente: MockClient(
                  (_) async => http.Response(
                    jsonEncode({
                      'error': 'sinCodigo',
                      'mensaje':
                          'Esta app es por invitación. '
                          'Pedile un código a Matías.',
                    }),
                    401,
                    headers: {
                      'content-type': 'application/json; charset=utf-8',
                    },
                  ),
                ),
              ),
            ),
          ),
          despuesDeAbrir: (t) async {
            await t.enterText(find.byType(TextField), 'ciao, come stai?');
            await t.pumpAndSettle();
            await t.tap(find.byIcon(Icons.send_rounded));
            await t.pumpAndSettle();
          },
        );

      case 'bar':
        // Con la escena ya empezada, una corrección adentro y el barista
        // cerrando: es lo que hay que mirar. Recién abierta solo se ve el
        // saludo.
        await dibujar(
          tester,
          cual,
          comoEnLaApp(
            PantallaChat(
              escena: Escena.bar,
              voz: VozFalsa(),
              servidor: _baristaDeMentira(),
            ),
          ),
          despuesDeAbrir: (t) async {
            for (final mio in const [
              'io volere un caffè',
              'quanto costa?',
              'ecco cinque euro',
            ]) {
              await t.enterText(find.byType(TextField), mio);
              await t.pumpAndSettle();
              await t.tap(find.byIcon(Icons.send_rounded));
              await t.pumpAndSettle();
            }
          },
        );

      default:
        throw ArgumentError('no sé dibujar "$cual"');
    }

    // El test dibuja bien pero no termina nunca de cerrarse. Como esto no
    // verifica nada, se sale y listo.
    exit(0);
  });
}
