import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/datos/avisos.dart';
import 'package:tukyliano/datos/progreso.dart';
import 'package:tukyliano/logica/recordatorio.dart';
import 'package:tukyliano/main.dart';

import 'util_pantalla.dart';

/// Que la app programe el aviso de verdad.
///
/// La cuenta de cuándo tiene que sonar se prueba en `recordatorio_test`.
/// Acá se prueba lo otro, que es lo que se rompe sin hacer ruido: que
/// alguien lo llame. Un aviso perfectamente calculado que nadie programa
/// se comporta exactamente igual que un aviso que no existe, y en el
/// celular tampoco se ve la diferencia hasta tres días después.
void main() {
  testWidgets('al arrancar pide permiso y deja el aviso puesto', (
    tester,
  ) async {
    final avisos = _AvisosDeMentira();
    usarPantallaDeCelular(tester);
    await tester.pumpWidget(
      TukylianoApp(
        progreso: Progreso(carpeta: () async => null),
        camino: caminoDePrueba(),
        avisos: avisos,
      ),
    );
    await tester.pumpAndSettle();

    expect(avisos.preparado, isTrue, reason: 'nunca pidió permiso');
    expect(avisos.programados, hasLength(1));
    expect(avisos.programados.single.hour, horaDelAviso);
  });

  testWidgets('sin permiso no programa nada, y la app anda igual', (
    tester,
  ) async {
    final avisos = _AvisosDeMentira(dejaAvisar: false);
    usarPantallaDeCelular(tester);
    await tester.pumpWidget(
      TukylianoApp(
        progreso: Progreso(carpeta: () async => null),
        camino: caminoDePrueba(),
        avisos: avisos,
      ),
    );
    await tester.pumpAndSettle();

    expect(avisos.preparado, isTrue);
    expect(avisos.programados, isEmpty);
    // Y la pantalla está ahí: decir que no al permiso no rompe nada.
    expect(find.text('Arrancá hoy'), findsOneWidget);
  });

  testWidgets('al irse a segundo plano lo vuelve a programar', (tester) async {
    // Es el momento que importa: el que practicó y suelta el teléfono.
    // Si no se reprogramara acá, el aviso seguiría apuntando a tres días
    // después de la última vez que *abrió* la app y no de la última vez
    // que practicó.
    final avisos = _AvisosDeMentira();
    usarPantallaDeCelular(tester);
    await tester.pumpWidget(
      TukylianoApp(
        progreso: Progreso(carpeta: () async => null),
        camino: caminoDePrueba(),
        avisos: avisos,
      ),
    );
    await tester.pumpAndSettle();
    expect(avisos.programados, hasLength(1));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();

    expect(avisos.programados, hasLength(2));
  });

  testWidgets('volver al frente no programa de más', (tester) async {
    // Sólo al irse. Si también se reprogramara al volver, Android
    // reescribiría la alarma dos veces por cada vez que se mira el
    // teléfono, para terminar siempre en el mismo lugar.
    final avisos = _AvisosDeMentira();
    usarPantallaDeCelular(tester);
    await tester.pumpWidget(
      TukylianoApp(
        progreso: Progreso(carpeta: () async => null),
        camino: caminoDePrueba(),
        avisos: avisos,
      ),
    );
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(avisos.programados, hasLength(1));
  });

  test('el aviso se cuenta desde el último día practicado', () async {
    // El pegamento entre el progreso y la cuenta: si `acomodarElAviso`
    // le pasara `DateTime.now()` en vez del último día, el aviso se
    // correría solo con abrir la app y no sonaría nunca.
    final avisos = _AvisosDeMentira()..preparado = true;
    final progreso = Progreso(carpeta: () async => null)..practico();

    await acomodarElAviso(avisos, progreso);

    expect(
      avisos.programados.single,
      cuandoAvisar(ultimoDia: DateTime.now(), ahora: DateTime.now()),
    );
  });
}

class _AvisosDeMentira implements Avisos {
  _AvisosDeMentira({this.dejaAvisar = true});

  final bool dejaAvisar;
  bool preparado = false;
  final List<DateTime> programados = [];
  int apagados = 0;

  @override
  Future<bool> preparar() async {
    preparado = true;
    return dejaAvisar;
  }

  @override
  Future<void> programar(DateTime cuando) async => programados.add(cuando);

  @override
  Future<void> apagar() async => apagados++;
}
