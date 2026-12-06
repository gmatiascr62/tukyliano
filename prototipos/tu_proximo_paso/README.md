# Prototipo: Tu próximo paso

Propuesta **aislada**, sin modificar el mapa ni el progreso actual. No se ejecutó Flutter ni se integró a la app. La tarjeta reemplazaría visualmente las seis luces y recomendaría continuar, repasar o celebrar. **Nunca borra ciudades ni pruebas aprobadas.**

## Archivos
- `proximo_paso.dart`: decisión pura, sin Flutter ni almacenamiento.
- `tarjeta_proximo_paso.dart`: widget Flutter de una tarjeta compacta.
- `proximo_paso_test.dart`: pruebas de lógica; mover a `flutter_app/test/` y ajustar el import al integrarlo.

## Para Claude: integración sugerida, NO automática
1. Revisar primero la decisión de producto con Matías. La antigua tarjeta de próxima lección fue retirada del mapa por ocupar espacio y resultar redundante. Esta nueva tarjeta debe demostrar que aporta valor, especialmente en pantallas pequeñas, o reducirse a una sola línea.
2. Si se aprueba, mover los dos archivos Dart de producción a `flutter_app/lib/` y adaptar imports/estilo a `Tema`.
3. Obtener la próxima lección **real** desde `Ciudad.lecciones` y `Progreso.hizo`, sin suponer que la ciudad tiene contenido.
4. Calcular días desde la última práctica sin modificar datos destructivamente. El campo `diaDeLaUltima` actual se mueve al cobrar semanas y NO es una fecha fiable de última práctica; conviene persistir una fecha independiente, migrando archivos anteriores. La lista `dias` sólo retiene hasta 60 fechas.
5. `ciudadRecienAprobada` necesita un evento transitorio real, no una bandera permanente. `alPulsar` debe navegar o repasar según `TipoPaso`. No hay botón funcional sin integración.
6. Si no existe repaso breve, el botón puede abrir una lección ya aprobada para repetirla; no prometer ejercicios personalizados aún.
7. Antes de activar, retirar/deshabilitar **toda** la lógica de pérdida de ciudades por inactividad, no sólo ocultar las luces: revisar `lib/logica/luces.dart`, llamadas a `cobrarSemanas`, `perderUnaLuz` y `olvidar`. Preservar `hechas` y pruebas ya aprobadas.
8. Añadir tests de navegación, migración, tamaño de pantalla, reloj alterado y progreso conservado.

## Ejemplo de uso
```dart
final paso = elegirProximoPaso(
  ciudadActual: 'Napoli',
  proximaLeccion: 'Il telefono',
  tieneLeccionesAprobadas: true,
  diasSinPracticar: 2,
  ciudadRecienAprobada: false,
  cursoDisponibleTerminado: false,
);
TarjetaProximoPaso(
  paso: paso,
  alPulsar: () {
    // TODO: conectar navegación según paso.tipo.
  },
);
```

**No fusionar ni publicar el prototipo sin probarlo.** Está preparado para que Claude lo revise y decida junto con Matías si merece reemplazar al semáforo.
