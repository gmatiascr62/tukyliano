import 'package:flutter/material.dart';
import 'proximo_paso.dart';

/// Componente aislado: no escribe progreso ni navega por su cuenta.
/// La pantalla anfitriona decide qué hace el botón.
class TarjetaProximoPaso extends StatelessWidget {
  const TarjetaProximoPaso({
    super.key,
    required this.paso,
    required this.alPulsar,
  });

  final PasoSugerido paso;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    final icono = switch (paso.tipo) {
      TipoPaso.repasar => Icons.replay_rounded,
      TipoPaso.celebrar => Icons.stars_rounded,
      TipoPaso.terminado => Icons.emoji_events_outlined,
      TipoPaso.empezar => Icons.explore_outlined,
      TipoPaso.continuar => Icons.menu_book_outlined,
    };
    return Material(
      color: Colors.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(16),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icono, color: const Color(0xFF28724E), size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(paso.titulo, style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15,
                    color: Color(0xFF173D2B),
                  )),
                  const SizedBox(height: 3),
                  Text(paso.detalle, maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5,
                      color: Color(0xFF3B5146))),
                ],
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              onPressed: alPulsar,
              child: Text(paso.accion),
            ),
          ],
        ),
      ),
    );
  }
}
