import 'package:flutter/material.dart';

import '../tema.dart';
import 'portada_racconto.dart';

/// Una tarjeta de la Biblioteca: la tapa arriba y debajo qué es.
///
/// Es la pieza de las filas que se corren de costado. La tapa manda —se
/// elige un cuento mirando el dibujo, no leyendo el título— así que ocupa
/// casi toda la tarjeta y el texto va abajo, chico.
///
/// Cuando no hay foto queda el dibujo de respaldo, el mismo juego de
/// portadas dibujadas a mano que usan los cuentos. No es un hueco gris:
/// una colección sin tapa se ve distinta, no se ve rota.
class TarjetaBiblioteca extends StatelessWidget {
  const TarjetaBiblioteca({
    super.key,
    required this.titulo,
    required this.detalle,
    required this.alTocar,
    this.foto = '',
    this.dibujo = '',
    this.seEscucha = false,
    this.cerrado = false,
    this.ancho = 168,
    this.alto,
  });

  final String titulo;

  /// El renglón de abajo: «Nivel 1 · 13 frasi», «25 capítulos».
  final String detalle;

  final VoidCallback alTocar;

  /// La foto de tapa en assets/racconti/, sin extensión. Vacía usa el
  /// dibujo.
  final String foto;

  /// Cuál de las portadas dibujadas le toca si no hay foto.
  final String dibujo;

  /// Si hay una voz grabada. Los cuentos sueltos no tienen: los lee el
  /// motor de voz del celular, que es otra cosa y conviene no prometerla
  /// con el mismo ícono.
  final bool seEscucha;

  /// True cuando todavía no se abrió: el camino lo entrega al pasar una
  /// prueba. Se muestra igual, con candado, porque saber que hay algo más
  /// adelante es parte de para qué está la vidriera.
  final bool cerrado;

  final double ancho;

  /// El alto de la tapa. Si no se dice, sale del ancho. Hace falta decirlo
  /// cuando el ancho es infinito —una tarjeta que ocupa todo el renglón—,
  /// porque ahí multiplicar da infinito y no hay con qué dibujar.
  final double? alto;

  @override
  Widget build(BuildContext context) {
    final alto = this.alto ?? ancho * 0.62;

    return SizedBox(
      width: ancho,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: alTocar,
          borderRadius: BorderRadius.circular(Tema.radioChico),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Tema.radioChico),
                child: SizedBox(
                  width: ancho,
                  height: alto,
                  // Lo cerrado se ve apagado: está ahí, pero todavía no es
                  // tuyo.
                  child: Opacity(
                    opacity: cerrado ? 0.45 : 1,
                    child: FotoRacconto(
                      nombre: foto,
                      ancho: ancho,
                      alto: alto,
                      respaldo: PortadaRacconto(imagen: dibujo, lado: alto),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Dos renglones siempre, aunque el título entre en uno: si no,
              // las tarjetas de una fila quedan de alturas distintas y el
              // renglón de abajo baila de una a otra.
              SizedBox(
                height: 36,
                child: Text(
                  titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Tema.titulo,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      detalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Tema.textoTenue,
                      ),
                    ),
                  ),
                  // Leer se puede siempre; escuchar, sólo donde hay una voz
                  // grabada. Por eso el libro está en todas y los
                  // auriculares no.
                  Icon(
                    cerrado ? Icons.lock_rounded : Icons.menu_book,
                    size: 14,
                    color: cerrado ? Tema.textoTenue : Tema.verde,
                  ),
                  if (seEscucha && !cerrado) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.headphones, size: 14, color: Tema.verde),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
