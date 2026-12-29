import 'package:flutter/material.dart';

import '../datos/reproductor.dart';
import '../datos/repositorio_lecturas.dart';
import '../datos/repositorio_racconti.dart';
import '../datos/voz.dart';
import '../widgets/pastilla.dart';
import 'pantalla_lecturas.dart';
import 'pantalla_podcast.dart';
import 'pantalla_racconti.dart';

/// Todo lo que hay para leer y escuchar, una pastilla al lado de la otra.
///
/// **Racconti**: los cuentos cortos, para leer. Son los únicos sin audio
/// grabado —los lee el motor de voz del celular, renglón por renglón— y
/// por eso también los únicos que no hay que bajar.
///
/// **Podcast**: episodios escritos y grabados para la app, en italiano fácil
/// y pensados para quien recién empieza.
///
/// **Favole**: las fábulas de La Fontaine leídas por voluntarios de
/// LibriVox. Pedazos de uno a tres minutos, con historias que uno ya
/// conoce.
///
/// **Pinocchio**: treinta y seis capítulos de ocho minutos. Es el escalón
/// que sigue, y —aunque suene al revés— es **más fácil** que las fábulas:
/// La Fontaine es verso del siglo XIX, con la palabra cortada para que
/// entre en el metro y el orden dado vuelta. Pinocchio es prosa para
/// chicos.
///
/// **Tuky**: la novela del perrito, contada por él. Es la misma que se lee en
/// Racconti, con los dibujos de cada escena adentro del texto.
///
/// Van juntas y no en varias secciones del inicio porque son la misma cosa
/// —italiano para leer y escuchar— con escalones distintos. Y porque el
/// inicio ya tiene sus botones y sus barras: una lista más lo convertiría
/// en un menú, que es de lo que el camino lo saca.
///
/// Racconti estaba afuera, con botón propio en el mapa, hasta que Matías
/// marcó los dos en rojo y pidió unirlos. La división era "tiene audio
/// grabado o no", que al alumno no le dice nada, y encima no se sostenía:
/// las dos novelas estaban de los dos lados. Siguen estando, y eso no es
/// repetir por repetir —en Racconti se leen sin bajar nada, en su pastilla
/// se escuchan— pero ahora al menos están en la misma pantalla.
/// El orden de las pastillas es el orden de este enum, y no es alfabético
/// ni el que fueron entrando. Primero lo de Matías —los cuentos y sus dos
/// novelas—, después lo prestado. Estaban al final, y como la fila no entra
/// en un celular, sus propias novelas eran lo único que había que deslizar
/// para encontrar.
enum QueSeEscucha {
  racconti('Racconti'),
  tuky('Tuky', archivo: 'assets/tuky.json', clave: 'capitulos'),
  // La otra novela de Matías, leída. El texto vive en racconti.json —ahí
  // se lee, con la traducción al lado— y este catálogo lo arma un script
  // a partir de aquél, para no escribirlo dos veces. Un test comprueba
  // que los dos digan lo mismo.
  ferrante('Ferrante',
      archivo: 'assets/ferrante.json', clave: 'capitulos'),
  favole('Favole', archivo: 'assets/favole.json', clave: 'favole'),
  pinocchio('Pinocchio',
      archivo: 'assets/pinocchio.json', clave: 'capitulos'),
  podcast('Podcast');

  const QueSeEscucha(this.nombre, {this.archivo = '', this.clave = ''});

  /// Lo que dice la pastilla.
  final String nombre;

  /// De qué catálogo sale, para las que son lecturas. El podcast y los
  /// racconti no usan ninguno: salen de otro lado.
  final String archivo;
  final String clave;

  bool get esLectura => archivo.isNotEmpty;
}

class PantallaEscuchar extends StatefulWidget {
  const PantallaEscuchar({
    super.key,
    this.reproductor,
    this.voz,
    this.repositorioRacconti,
    this.bloqueados = const {},
    this.empezarEn = QueSeEscucha.racconti,
  });

  final Reproductor? reproductor;

  /// Lo que necesitan los racconti, que no tienen audio grabado: los lee el
  /// motor de voz del celular.
  final Voz? voz;
  final RepositorioRacconti? repositorioRacconti;

  /// Los cuentos todavía cerrados, del id al motivo. Viene de afuera porque
  /// quien sabe qué prueba se aprobó es el camino.
  final Map<String, String> bloqueados;

  /// Con cuál se abre. Racconti por omisión: son los más cortos y los
  /// únicos que no hay que bajar, así que es por donde empieza el que
  /// recién llega.
  final QueSeEscucha empezarEn;

  @override
  State<PantallaEscuchar> createState() => _PantallaEscucharState();
}

class _PantallaEscucharState extends State<PantallaEscuchar> {
  late QueSeEscucha _cual = widget.empezarEn;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        // No entran todas en un celular, así que la fila se deja correr de
        // costado en vez de apretarlas.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final cual in QueSeEscucha.values) ...[
                Pastilla(
                  texto: cual.nombre,
                  activa: _cual == cual,
                  alTocar: () => setState(() => _cual = cual),
                ),
                if (cual != QueSeEscucha.values.last)
                  const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          // Con key para que al cambiar de pastilla cada pantalla se arme de
          // nuevo en vez de quedarse con el estado de la otra.
          child: switch (_cual) {
            QueSeEscucha.racconti => PantallaRacconti(
                key: const ValueKey('racconti'),
                repositorio: widget.repositorioRacconti,
                voz: widget.voz,
                bloqueados: widget.bloqueados,
              ),
            QueSeEscucha.podcast => PantallaPodcast(
                key: const ValueKey('podcast'),
                reproductor: widget.reproductor,
              ),
            _ => PantallaLecturas(
                key: ValueKey(_cual.name),
                repositorio: RepositorioLecturas(
                  archivo: _cual.archivo,
                  clave: _cual.clave,
                ),
                reproductor: widget.reproductor,
              ),
          },
        ),
      ],
    );
  }
}
