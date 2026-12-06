/// Prototipo independiente. No importa código de Tukyliano.
enum TipoPaso { empezar, continuar, repasar, celebrar, terminado }

class PasoSugerido {
  const PasoSugerido(this.tipo, this.titulo, this.detalle, this.accion);
  final TipoPaso tipo;
  final String titulo;
  final String detalle;
  final String accion;
}

/// [diasSinPracticar] debe venir del último día REAL de práctica.
/// [ciudadRecienAprobada] sólo debe ser true una vez tras aprobar.
PasoSugerido elegirProximoPaso({
  required String? ciudadActual,
  required String? proximaLeccion,
  required bool tieneLeccionesAprobadas,
  required int? diasSinPracticar,
  required bool ciudadRecienAprobada,
  required bool cursoDisponibleTerminado,
}) {
  if (ciudadRecienAprobada && ciudadActual != null) {
    return PasoSugerido(TipoPaso.celebrar, '¡Ciudad completada!',
        'Terminaste $ciudadActual. ¡Buen trabajo!', 'Seguir viajando');
  }
  if (tieneLeccionesAprobadas && diasSinPracticar != null &&
      diasSinPracticar >= 7) {
    return const PasoSugerido(TipoPaso.repasar, 'Volvé a practicar',
        '¿Repasamos unos minutos? Lo aprendido sigue siendo tuyo.', 'Repasar');
  }
  if (cursoDisponibleTerminado) {
    return const PasoSugerido(TipoPaso.terminado, '¡Llegaste hasta acá!',
        'Terminaste las lecciones disponibles.', 'Repasar');
  }
  if (ciudadActual == null || proximaLeccion == null) {
    return const PasoSugerido(TipoPaso.empezar, 'Empezá tu viaje',
        'Elegí la primera lección en el mapa.', 'Ir al mapa');
  }
  return PasoSugerido(TipoPaso.continuar, 'Tu próximo paso',
      '$ciudadActual · $proximaLeccion', 'Continuar');
}
