import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/constantes.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/datos/repositorio_particelle.dart';
import 'package:tukyliano/main.dart';
import 'package:tukyliano/modelos/seccion.dart';
import 'package:tukyliano/pantallas/pantalla_gramatica.dart';
import 'package:tukyliano/widgets/boton_opcion.dart';
import 'package:tukyliano/modelos/destino.dart';
import 'package:tukyliano/pantallas/pantalla_biblioteca.dart';

import 'escucha_falsa.dart';
import 'util_pantalla.dart';
import 'voz_falsa.dart';

/// Sin carpeta el progreso no se escribe en ningún lado: vale solo para el
/// test que lo está corriendo.
Progreso _progresoDePrueba() => Progreso(carpeta: () async => null);

/// Un repositorio de partículas que lee el asset de verdad del disco.
///
/// A diferencia del de Via, que trae una frase inventada, éste abre el JSON
/// que se publica: así el test también avisa si el archivo no se puede leer
/// o se quedó sin frases. En un widget test rootBundle no resuelve nunca
/// —el mismo problema que el camino—, por eso se lee con File.
RepositorioParticelle _particellaDeVerdad(String asset) =>
    RepositorioParticelle(
      asset: asset,
      urlRemoto: 'https://ejemplo.invalido/no-existe.json',
      archivoLocal: 'no-se-guarda.json',
      leerAsset: (ruta) async => File(ruta).readAsStringSync(),
      cliente: MockClient((_) async => http.Response('', 404)),
      carpeta: () async => null,
    );

RepositorioParticelle _viaConUnaFrase() => RepositorioParticelle(
  asset: assetVia,
  urlRemoto: urlViaRemoto,
  archivoLocal: archivoViaLocal,
  leerAsset: (_) async => '''
        {"version": 1, "frases": [
          {"frase": "___ via, è tardi.", "correcta": "Vado", "es": "me voy",
           "opciones": ["Vado", "Porto", "Butto", "Mando"],
           "explicacion": "andare via = irse.", "persona": "io"}
        ]}
      ''',
  cliente: MockClient((_) async => http.Response('', 404)),
  carpeta: () async => null,
);

Future<void> _abrir(WidgetTester tester, {Widget? app}) async {
  usarPantallaDeCelular(tester);
  await tester.pumpWidget(
    app ??
        TukylianoApp(
          progreso: _progresoDePrueba(),
          camino: caminoDePrueba(),
          // Con los cuentos leídos del disco: si no, la Biblioteca los
          // pide por rootBundle, que bajo el reloj falso no contesta
          // nunca, y su estante no se dibuja.
          racconti: raccontiDePrueba(),
        ),
  );
  await tester.pumpAndSettle();
}

Future<void> _volver(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back));
  await tester.pumpAndSettle();
}

/// Cuántas fotos tiene el álbum entero, contadas del camino de verdad.
///
/// Estaba escrito a mano —"20 fotos"— y se rompía cada vez que una ciudad
/// nueva traía las suyas, que es justo cuando uno no quiere que un test
/// falle por algo que no es un error.
int get _cuantasFotos {
  final json =
      jsonDecode(File('assets/percorso.json').readAsStringSync())
          as Map<String, dynamic>;
  var cuantas = 0;
  for (final ciudad in json['ciudades'] as List) {
    cuantas += ((ciudad as Map)['album'] as List? ?? const []).length;
  }
  return cuantas;
}

void main() {
  // En los tests no hay plugins de plataforma, así que la carga de verbos
  // (path_provider) falla y la sección Verbi queda sin datos. Acá se verifica
  // la navegación; el parseo se prueba en modelo_verbo_test.dart.
  testWidgets('en el mapa están las tres herramientas, y solo esas tres', (
    WidgetTester tester,
  ) async {
    await _abrir(tester);

    // Son tres, no cinco: gramática y hablar están adentro de la ciudad.
    // Esto lo marcó Matías mirando el APK, así que el test mira las dos
    // cosas —las que tienen que estar y las que no— y no solo las primeras:
    // si solo mirara las tres, volver a poner las cinco pasaría en verde.
    for (final destino in herramientasDelMapa) {
      expect(
        find.byTooltip(destino.etiqueta),
        findsOneWidget,
        reason: destino.name,
      );
    }
    for (final destino in paraPracticarMas) {
      expect(
        find.byTooltip(destino.etiqueta),
        findsNothing,
        reason: destino.name,
      );
    }
    expect(
      herramientasDelMapa.length + paraPracticarMas.length,
      Destino.values.length,
      reason: 'ningún destino puede quedar sin pantalla de dónde salir',
    );

    // El inicio no es una sección: no hay de dónde volver.
    expect(find.byIcon(Icons.arrow_back), findsNothing);
  });

  testWidgets('la barra de abajo cuenta los días seguidos, no las luces', (
    WidgetTester tester,
  ) async {
    // Acá hubo seis luces, y antes de las luces una semana dibujada. Lo
    // pidió Matías: vuelve la semana, con los días seguidos adelante. Con
    // la racha no se pierde nada por no venir; se corta y se empieza otra.
    final progreso = _progresoDePrueba()..termino('olbia-1');
    await _abrir(
      tester,
      app: TukylianoApp(progreso: progreso, camino: caminoDePrueba()),
    );

    // Practicó hoy y nada más: un día, y en singular.
    expect(find.text('día practicando'), findsOneWidget);
    expect(find.text('días seguidos'), findsNothing);

    // De las luces no quedó nada, ni la fila ni el renglón que contaba
    // cuánto faltaba para la próxima.
    expect(find.textContaining('luz'), findsNothing);
    expect(find.textContaining('luces'), findsNothing);
    expect(find.textContaining('prendés'), findsNothing);
  });

  testWidgets('sin practicar hoy ni ayer la racha está cortada', (
    WidgetTester tester,
  ) async {
    // Sin ninguna lección hecha no se practicó nunca, así que no hay
    // racha. En cero el cartel no reta con un "0 días": dice qué hacer.
    await _abrir(tester);

    expect(find.text('Arrancá hoy'), findsOneWidget);
    expect(find.text('día practicando'), findsNothing);
  });

  testWidgets('la barra ya no nombra la lección que toca', (
    WidgetTester tester,
  ) async {
    // Había un tercer renglón, "Seguís en Olbia · La prueba de Olbia".
    // Lo sacó Matías: sólo los días. El test queda para que no vuelva
    // solo, porque es el tipo de cosa que se repone sin querer.
    final progreso = _progresoDePrueba();
    for (var i = 1; i <= 10; i++) {
      progreso.termino('olbia-$i');
    }
    await _abrir(
      tester,
      app: TukylianoApp(progreso: progreso, camino: caminoDePrueba()),
    );

    expect(find.textContaining('Seguís en'), findsNothing);
    expect(find.textContaining('La prueba de Olbia'), findsNothing);
  });

  testWidgets('el botón de abajo abre el álbum del viaje, y la flecha vuelve', (
    WidgetTester tester,
  ) async {
    // Antes el álbum se abría tocando al perrito del mapa, y no lo
    // encontraba nadie: una marca de posición no parece un botón. Ahora
    // es la mitad derecha de la barra y lo dice con todas las letras. La
    // puerta se prueba desde la app entera y no desde el mapa suelto,
    // porque lo que se rompe fácil es el cableado —quién abre qué y
    // adónde vuelve—.
    await _abrir(tester);

    await tester.tap(find.text('Guarda il mio album'));
    await tester.pumpAndSettle();
    expect(find.text('El álbum del viaje'), findsWidgets);

    // De cero no hay ninguna abierta, pero el álbum se ve igual: las
    // tapadas dicen cuánto falta.
    expect(find.text('0 de $_cuantasFotos fotos'), findsOneWidget);
    // Una por ciudad con álbum: la primera foto de cada una se abre a
    // las dos lecciones de esa ciudad.
    expect(find.text('Faltan 2 lecciones'), findsWidgets);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text(primeraCiudad), findsOneWidget);
  });

  testWidgets('con dos lecciones hechas el álbum tiene su primera foto', (
    WidgetTester tester,
  ) async {
    final progreso = _progresoDePrueba()
      ..termino('olbia-1')
      ..termino('olbia-2');
    await _abrir(
      tester,
      app: TukylianoApp(progreso: progreso, camino: caminoDePrueba()),
    );

    await tester.tap(find.text('Guarda il mio album'));
    await tester.pumpAndSettle();

    expect(find.text('1 de $_cuantasFotos fotos'), findsOneWidget);
    expect(find.text('Selfie en la playa de Pittulongu'), findsOneWidget);
  });

  testWidgets('entrar a una sección y volver al inicio con la flecha', (
    WidgetTester tester,
  ) async {
    await _abrir(tester);

    await entrarA(tester, Destino.biblioteca);
    expect(find.text('Racconti'), findsWidgets);

    await _volver(tester);
    expect(find.text('Palermo'), findsOneWidget);
  });

  testWidgets('la Biblioteca junta en una pantalla lo que eran dos botones', (
    WidgetTester tester,
  ) async {
    // Eran Racconti y Escuchar, dos puertas al costado del mapa. Matías las
    // marcó en rojo: eran la misma cosa partida por si el texto tenía audio
    // grabado o no, que al alumno no le dice nada. Ahora es una sola, y cada
    // colección es una pastilla adentro.
    await _abrir(tester);
    await entrarA(tester, Destino.biblioteca);

    // Racconti y Novelas, que son los dos que antes eran botones
    // distintos del mapa. Favole y Podcast salen de catálogos que en este
    // test no se pueden leer —rootBundle no contesta con el reloj falso—
    // y su estante no se dibuja; los cubre biblioteca_test.dart, que sí
    // se los pasa.
    for (final cual in [EnLaBiblioteca.racconti, EnLaBiblioteca.novelas]) {
      final estante = find.text(cual.nombre);
      // Con el scrollable dicho a mano: en esta pantalla hay varios —el
      // de la lista y el de cada fila que se corre de costado— y sin
      // elegir uno, scrollUntilVisible no sabe cuál mover.
      await tester.scrollUntilVisible(
        estante,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(estante, findsWidgets, reason: cual.name);
    }
  });

  testWidgets('la Biblioteca abre mostrando todo', (WidgetTester tester) async {
    // La portada con un estante por tipo de cosa, que es lo que pidió
    // Matías: entrar y ver qué hay, no tener que elegir primero. Y sin
    // fila de pastillas arriba, que es lo que pidió después.
    await _abrir(tester);
    await entrarA(tester, Destino.biblioteca);

    expect(find.textContaining('Ver tod'), findsWidgets);
    expect(find.byTooltip('Volver a la biblioteca'), findsNothing);
  });

  testWidgets('gramática abre los siete temas', (WidgetTester tester) async {
    await _abrir(tester);
    await entrarA(tester, Destino.gramatica);

    for (final (seccion, _, _) in PantallaGramatica.temas) {
      expect(find.text(seccion.etiqueta), findsOneWidget, reason: seccion.name);
    }
  });

  testWidgets('desde un tema se vuelve a la lista de temas, no al inicio', (
    WidgetTester tester,
  ) async {
    await _abrir(tester);
    await entrarA(tester, Destino.gramatica);

    await tester.tap(find.text('Articoli'));
    await tester.pumpAndSettle();
    expect(find.text('Cargando verbos...'), findsNothing);

    await _volver(tester);
    // La lista de temas, no el inicio.
    expect(find.text('Preposizioni'), findsOneWidget);
    expect(find.text('Palermo'), findsNothing);

    await _volver(tester);
    expect(find.text('Palermo'), findsOneWidget);
  });

  testWidgets('Ci y Ne ya tienen sus frases, y ninguna sección dice '
      '«Próximamente»', (WidgetTester tester) async {
    // Hasta que Roma enseñó ci y ne, estos dos temas estaban en la lista
    // con un cartel de «Próximamente». Era el único agujero visible de la
    // app, y se volvió raro justo cuando la ciudad empezó a enseñarlos.
    await _abrir(
      tester,
      app: TukylianoApp(
        ci: _particellaDeVerdad(assetCi),
        ne: _particellaDeVerdad(assetNe),
        progreso: _progresoDePrueba(),
        camino: caminoDePrueba(),
      ),
    );
    await entrarA(tester, Destino.gramatica);

    expect(find.text('Próximamente'), findsNothing);

    for (final seccion in [Seccion.ci, Seccion.ne]) {
      await tester.tap(find.text(seccion.etiqueta));
      await tester.pumpAndSettle();

      expect(find.text('Próximamente'), findsNothing, reason: seccion.name);
      expect(
        find.text('Todavía no hay frases cargadas.'),
        findsNothing,
        reason: '${seccion.name}: no pudo leer su JSON',
      );
      // Una frase de verdad: el botón de verificar y los cuatro para elegir.
      expect(find.text('Verificar'), findsOneWidget, reason: seccion.name);
      expect(find.byType(BotonOpcion), findsNWidgets(4), reason: seccion.name);
      await _volver(tester);
    }
  });

  testWidgets('Parlare entra a la pronunciación', (WidgetTester tester) async {
    // Con el micrófono de verdad no hay plugin en un test, así que se le pasa
    // uno de mentira: lo que se prueba es que el botón lleve al ejercicio.
    await _abrir(
      tester,
      app: TukylianoApp(
        camino: caminoDePrueba(),
        voz: VozFalsa(),
        escucha: EscuchaFalsa(),
        progreso: _progresoDePrueba(),
      ),
    );

    await entrarA(tester, Destino.hablar);
    expect(find.text('DECILA EN VOZ ALTA'), findsOneWidget);
  });

  testWidgets('Via entra a la práctica, con sus dos modos', (
    WidgetTester tester,
  ) async {
    await _abrir(
      tester,
      app: TukylianoApp(
        via: _viaConUnaFrase(),
        progreso: _progresoDePrueba(),
        camino: caminoDePrueba(),
      ),
    );

    await entrarA(tester, Destino.gramatica);
    await tester.tap(find.text('Via'));
    await tester.pumpAndSettle();

    expect(find.text('Próximamente'), findsNothing);
    expect(find.text('Elegir'), findsOneWidget);
    expect(find.text('Escribir'), findsOneWidget);
  });

  testWidgets('Chat abre en la charla guionada y no pide ninguna clave', (
    WidgetTester tester,
  ) async {
    await _abrir(
      tester,
      app: TukylianoApp(
        progreso: _progresoDePrueba(),
        camino: caminoDePrueba(),
      ),
    );

    await entrarA(tester, Destino.chat);

    // La charla del bar anda sin internet y sin clave.
    expect(find.text('Al bar'), findsOneWidget);

    // Y la libre tampoco pide clave: habla con el servidor propio, que es el
    // que tiene el modelo del otro lado. La pantalla que pedía pegar una
    // clave de Google ya no existe.
    await tester.tap(find.text('Libre'));
    await tester.pumpAndSettle();
    expect(find.textContaining('clave'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('del mapa a una lección: Olbia, Empezar, y la primera regla', (
    WidgetTester tester,
  ) async {
    // El camino entero, de punta a punta, en la app de verdad: es lo que
    // hace alguien que abre la app por primera vez.
    await _abrir(tester);

    await tester.tap(find.text(primeraCiudad));
    await tester.pumpAndSettle();
    expect(find.text('Cómo suena el italiano'), findsOneWidget);

    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();

    // Arranca explicando, no preguntando: es lo que la hacía imposible
    // para el que no sabe nada.
    expect(find.text('Las vocales son las mismas'), findsOneWidget);

    // Y la cruz devuelve a la ciudad, sin darla por hecha.
    await tester.tap(find.byTooltip('Salir'));
    await tester.pumpAndSettle();
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('con las lecciones hechas, Empezar abre la prueba de la ciudad', (
    WidgetTester tester,
  ) async {
    final progreso = _progresoDePrueba();
    for (var i = 1; i <= 10; i++) {
      progreso.termino('olbia-$i');
    }
    await _abrir(
      tester,
      app: TukylianoApp(progreso: progreso, camino: caminoDePrueba()),
    );

    await tester.tap(find.text(primeraCiudad));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Empezar'), 150);
    await tester.ensureVisible(find.text('Empezar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();

    // Pregunta de entrada: la prueba no enseña nada, toma.
    expect(find.text('Comprobar'), findsOneWidget);
    expect(find.text('Palabra nueva'), findsNothing);
    expect(find.text('Terminar'), findsNothing);

    // Y se sale sin darla por hecha.
    await tester.tap(find.byTooltip('Salir'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('La prueba de Olbia'), 150);
    expect(find.text('La prueba de Olbia'), findsOneWidget);
    expect(progreso.hizo('olbia-prueba'), isFalse);
  });
}
