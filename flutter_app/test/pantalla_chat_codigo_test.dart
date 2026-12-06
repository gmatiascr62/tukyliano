// Lo que pasa en el chat cuando el servidor pide el código de invitación.
//
// El servidor ya sabía rechazar sin código desde siempre, pero la app no
// tenía dónde escribirlo: el alumno veía un cartel y no podía hacer nada.
// Lo que se mide acá es el camino entero, que es lo único que importa:
// rebota, aparece el campo, se escribe el código, y la frase que había
// quedado colgada sale sola sin volver a escribirla.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/datos/invitacion.dart';
import 'package:tukyliano/datos/quien_soy.dart';
import 'package:tukyliano/datos/repositorio_diccionario.dart';
import 'package:tukyliano/ia/servidor.dart';
import 'package:tukyliano/pantallas/pantalla_chat.dart';
import 'package:tukyliano/tema.dart';

import 'util_pantalla.dart';
import 'voz_falsa.dart';

const String _elCodigoBueno = 'tuky-matias';

const String _diccionarioDePrueba = '''
{
  "version": 1,
  "credito": "de prueba",
  "it": {"pane": ["pan"]},
  "es": {"pan": ["pane"]}
}
''';

/// Lo que viajó en cada pedido, para poder mirar el código.
class _Espia {
  final List<Map<String, dynamic>> pedidos = [];
  String? get ultimoCodigo => pedidos.last['codigo'] as String?;
}

/// Un servidor que se comporta como el de verdad: deja pasar sólo con el
/// código bueno, y si no manda los mismos motivos que manda el real.
MockClient _elPortero(_Espia espia) => MockClient((pedido) async {
  final cuerpo = jsonDecode(pedido.body) as Map<String, dynamic>;
  espia.pedidos.add(cuerpo);
  final codigo = (cuerpo['codigo'] as String? ?? '').trim();

  Map<String, String> comoJson = {
    'content-type': 'application/json; charset=utf-8',
  };
  if (codigo.isEmpty) {
    return http.Response(
      jsonEncode({
        'error': 'sinCodigo',
        'mensaje': 'Esta app es por invitación. Pedile un código a Matías.',
      }),
      401,
      headers: comoJson,
    );
  }
  if (codigo != _elCodigoBueno) {
    return http.Response(
      jsonEncode({
        'error': 'codigoQueNoEs',
        'mensaje': 'Ese código no sirve. Fijate que esté bien copiado.',
      }),
      401,
      headers: comoJson,
    );
  }
  return http.Response(
    jsonEncode({'texto': 'Benissimo!'}),
    200,
    headers: comoJson,
  );
});

Future<(_Espia, Invitacion)> _abrir(
  WidgetTester tester, {
  Directory? carpeta,
}) async {
  // Sólo se borra la que se armó acá: la que llega por parámetro la borra
  // el test que la creó, y borrarla dos veces revienta.
  final Directory dir;
  if (carpeta == null) {
    dir = Directory.systemTemp.createTempSync('chat_codigo_test');
    addTearDown(() => dir.deleteSync(recursive: true));
  } else {
    dir = carpeta;
  }
  final espia = _Espia();
  final invitacion = Invitacion(carpeta: () async => dir);
  usarPantallaDeCelular(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: Tema.datos,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(14),
          child: PantallaChat(
            servidor: Servidor(
              url: 'https://servidor-de-mentira',
              cliente: _elPortero(espia),
            ),
            quienSoy: QuienSoy(carpeta: () async => dir),
            voz: VozFalsa(),
            invitacion: invitacion,
            diccionario: RepositorioDiccionario(
              leerAsset: (_) async => _diccionarioDePrueba,
            ),
            azar: Random(3),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (espia, invitacion);
}

Future<void> _escribirYMandar(WidgetTester tester, String texto) async {
  await tester.enterText(find.byType(TextField).first, texto);
  // El pump hace falta: el botón de mandar se habilita recién cuando la
  // pantalla se vuelve a dibujar con el campo lleno. Sin esto el tap cae
  // sobre un botón apagado y no sale ningún pedido.
  await tester.pump();
  await tester.tap(find.byIcon(Icons.send_rounded));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin código, el chat lo pide en vez de dejar un cartel muerto', (
    WidgetTester tester,
  ) async {
    await _abrir(tester);

    await _escribirYMandar(tester, 'ciao');

    // El cartel del servidor se ve...
    expect(find.textContaining('Esta app es por invitación'), findsOneWidget);
    // ...y abajo hay dónde escribirlo, con el botón para entrar.
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Tu código'), findsOneWidget);
  });

  testWidgets('con el código, lo que había quedado colgado sale solo', (
    WidgetTester tester,
  ) async {
    // Es la parte que más se nota: si hubiera que volver a escribir la
    // frase, el código se sentiría un castigo en vez de un trámite.
    final (espia, _) = await _abrir(tester);
    await _escribirYMandar(tester, 'ciao');

    await tester.enterText(find.byType(TextField).last, _elCodigoBueno);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(espia.ultimoCodigo, _elCodigoBueno);
    expect(find.text('Benissimo!'), findsOneWidget);
    // Y el campo del código se fue: no se vuelve a pedir.
    expect(find.text('Entrar'), findsNothing);
  });

  testWidgets('el código queda guardado para la próxima vez', (
    WidgetTester tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('chat_codigo_guardado');
    addTearDown(() => dir.deleteSync(recursive: true));

    await _abrir(tester, carpeta: dir);
    await _escribirYMandar(tester, 'ciao');
    await tester.enterText(find.byType(TextField).last, _elCodigoBueno);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    // Otra invitación sobre la misma carpeta: es lo que pasa al reabrir.
    final despues = Invitacion(carpeta: () async => dir);
    await despues.cargar();
    expect(despues.codigo, _elCodigoBueno);
  });

  testWidgets('con un código equivocado lo vuelve a pedir, y lo dice', (
    WidgetTester tester,
  ) async {
    await _abrir(tester);
    await _escribirYMandar(tester, 'ciao');

    await tester.enterText(find.byType(TextField).last, 'cualquier-cosa');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Ese código no sirve'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('con el código guardado de antes no pregunta nada', (
    WidgetTester tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('chat_codigo_previo');
    addTearDown(() => dir.deleteSync(recursive: true));
    await Invitacion(carpeta: () async => dir).guardar(_elCodigoBueno);

    final (espia, invitacion) = await _abrir(tester, carpeta: dir);
    await invitacion.listo();
    await _escribirYMandar(tester, 'ciao');

    expect(espia.ultimoCodigo, _elCodigoBueno);
    expect(find.text('Entrar'), findsNothing);
    expect(find.text('Benissimo!'), findsOneWidget);
  });
}
