// El código de invitación: lo único que separa "se lo di a alguien" de
// "cualquiera que encuentre el APK gasta la cuota de Matías".
//
// La dirección del servidor viaja adentro de la app, así que esconder el
// repositorio no alcanza: el que tiene el APK la tiene. Por eso lo que se
// mide acá es que el código se guarde, se lea de vuelta y viaje en cada
// pedido, y que no tape nada que no tenga que tapar.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/buscador_de_palabras.dart';
import 'package:tukyliano/datos/invitacion.dart';
import 'package:tukyliano/datos/quien_soy.dart';
import 'package:tukyliano/ia/servidor.dart';
import 'package:tukyliano/logica/diccionario_buscar.dart';
import 'package:tukyliano/modelos/diccionario.dart';

/// Una carpeta de verdad y descartable: el código se guarda en un archivo,
/// y con una de mentira no se probaría que vuelve a leerse.
Directory _carpetaNueva() =>
    Directory.systemTemp.createTempSync('invitacion_test');

/// Un servidor de mentira que anota con qué código lo llamaron.
class _ServidorEspia implements Servidor {
  String? ultimoCodigo;

  @override
  Future<String> charlar({
    required String quien,
    required String saludo,
    required List<Map<String, String>> mensajes,
    String escena = 'libre',
    String codigo = '',
  }) async {
    ultimoCodigo = codigo;
    return 'va bene';
  }

  @override
  Future<PalabraDelServidor> queQuiereDecir({
    required String quien,
    required String palabra,
    String donde = '',
    String codigo = '',
  }) async {
    ultimoCodigo = codigo;
    return const PalabraDelServidor();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('guardar y volver a leer', () {
    test('sin nada guardado no hay código', () async {
      final invitacion = Invitacion(carpeta: () async => null);
      await invitacion.cargar();

      expect(invitacion.codigo, '');
      expect(invitacion.hay, isFalse);
    });

    test('lo que se guarda sobrevive a cerrar la app', () async {
      final carpeta = _carpetaNueva();
      addTearDown(() => carpeta.deleteSync(recursive: true));

      await Invitacion(carpeta: () async => carpeta).guardar('tuky-matias');

      // Otra instancia: es lo que pasa al volver a abrir la app.
      final despues = Invitacion(carpeta: () async => carpeta);
      await despues.cargar();

      expect(despues.codigo, 'tuky-matias');
      expect(despues.hay, isTrue);
    });

    test('se le sacan los espacios: copiar y pegar los trae', () async {
      // Un código pegado de un mensaje viene con espacios o un salto de
      // línea, y un espacio de más lo haría rebotar sin que se vea por qué.
      final carpeta = _carpetaNueva();
      addTearDown(() => carpeta.deleteSync(recursive: true));
      final invitacion = Invitacion(carpeta: () async => carpeta);

      await invitacion.guardar('  tuky-matias\n');

      expect(invitacion.codigo, 'tuky-matias');
    });

    test('olvidarlo lo borra de verdad, no sólo de la memoria', () async {
      final carpeta = _carpetaNueva();
      addTearDown(() => carpeta.deleteSync(recursive: true));

      final invitacion = Invitacion(carpeta: () async => carpeta);
      await invitacion.guardar('viejo');
      await invitacion.olvidar();

      expect(invitacion.hay, isFalse);
      final despues = Invitacion(carpeta: () async => carpeta);
      await despues.cargar();
      expect(despues.codigo, '');
    });

    test('sin dónde guardar igual vale para esta sesión', () async {
      // Es lo que pasa en los tests y si el celular no deja escribir: el
      // código no se pierde hasta cerrar la app, que es mejor que nada.
      final invitacion = Invitacion(carpeta: () async => null);

      await invitacion.guardar('igual-anda');

      expect(invitacion.codigo, 'igual-anda');
    });

    test('listo() lee una sola vez por más que se llame diez', () async {
      final carpeta = _carpetaNueva();
      addTearDown(() => carpeta.deleteSync(recursive: true));
      await Invitacion(carpeta: () async => carpeta).guardar('uno');

      var cuantasVeces = 0;
      final invitacion = Invitacion(
        carpeta: () async {
          cuantasVeces++;
          return carpeta;
        },
      );
      await Future.wait([
        invitacion.listo(),
        invitacion.listo(),
        invitacion.listo(),
      ]);

      expect(invitacion.codigo, 'uno');
      expect(cuantasVeces, 1);
    });
  });

  group('el código viaja en los pedidos', () {
    test('la búsqueda de una palabra lo manda', () async {
      final carpeta = _carpetaNueva();
      addTearDown(() => carpeta.deleteSync(recursive: true));
      await Invitacion(carpeta: () async => carpeta).guardar('tuky-elena');

      final espia = _ServidorEspia();
      final buscador = BuscadorDePalabras(
        servidor: espia,
        quienSoy: QuienSoy(carpeta: () async => null),
        invitacion: Invitacion(carpeta: () async => carpeta),
        esperar: (_) async {},
      );

      await buscador.buscar(const Diccionario(), 'sbadigliare');

      expect(espia.ultimoCodigo, 'tuky-elena');
    });

    test('sin código manda vacío, que es lo que el servidor rechaza', () async {
      final espia = _ServidorEspia();
      final buscador = BuscadorDePalabras(
        servidor: espia,
        quienSoy: QuienSoy(carpeta: () async => null),
        invitacion: Invitacion(carpeta: () async => null),
        esperar: (_) async {},
      );

      await buscador.buscar(const Diccionario(), 'sbadigliare');

      expect(espia.ultimoCodigo, '');
    });

    test(
      'una palabra que el diccionario de la app sabe no sale a internet',
      () {
        // Es lo que hace que el código no haga falta para casi nada: sin
        // invitación el alumno sigue teniendo todo el diccionario del APK.
        expect(traducir(_conCasa, 'casa')?.comoSeDice, isNotEmpty);
      },
    );
  });

  group('qué falla pide el código', () {
    test('los dos motivos que el alumno puede arreglar escribiendo', () {
      expect(esPorElCodigo('sinCodigo'), isTrue);
      expect(esPorElCodigo('codigoQueNoEs'), isTrue);
    });

    test('las demás no: escribir un código no las arregla', () {
      for (final motivo in [
        'topeDeLaPersona',
        'topeDelServidor',
        'cuota',
        'tardo',
        'caido',
        'sinInternet',
        'roto',
      ]) {
        expect(esPorElCodigo(motivo), isFalse, reason: motivo);
      }
    });
  });
}

const Diccionario _conCasa = Diccionario(
  italiano: {
    'casa': ['casa'],
  },
);
