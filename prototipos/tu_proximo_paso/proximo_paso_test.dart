import 'package:flutter_test/flutter_test.dart';
import 'proximo_paso.dart';

void main() {
  test('nuevo alumno empieza', () {
    final p = elegirProximoPaso(
      ciudadActual: null, proximaLeccion: null,
      tieneLeccionesAprobadas: false, diasSinPracticar: null,
      ciudadRecienAprobada: false, cursoDisponibleTerminado: false);
    expect(p.tipo, TipoPaso.empezar);
  });
  test('tras una semana recomienda repasar sin quitar progreso', () {
    final p = elegirProximoPaso(
      ciudadActual: 'Napoli', proximaLeccion: 'Il telefono',
      tieneLeccionesAprobadas: true, diasSinPracticar: 8,
      ciudadRecienAprobada: false, cursoDisponibleTerminado: false);
    expect(p.tipo, TipoPaso.repasar);
  });
  test('alumno activo continúa', () {
    final p = elegirProximoPaso(
      ciudadActual: 'Napoli', proximaLeccion: 'Il telefono',
      tieneLeccionesAprobadas: true, diasSinPracticar: 2,
      ciudadRecienAprobada: false, cursoDisponibleTerminado: false);
    expect(p.tipo, TipoPaso.continuar);
  });
  test('aprobación reciente tiene prioridad', () {
    final p = elegirProximoPaso(
      ciudadActual: 'Palermo', proximaLeccion: 'La prima lezione',
      tieneLeccionesAprobadas: true, diasSinPracticar: 9,
      ciudadRecienAprobada: true, cursoDisponibleTerminado: false);
    expect(p.tipo, TipoPaso.celebrar);
  });
  test('curso terminado ofrece repasar', () {
    final p = elegirProximoPaso(
      ciudadActual: 'Napoli', proximaLeccion: null,
      tieneLeccionesAprobadas: true, diasSinPracticar: 0,
      ciudadRecienAprobada: false, cursoDisponibleTerminado: true);
    expect(p.tipo, TipoPaso.terminado);
  });
}
