import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../datos/reproductor.dart';
import '../modelos/lectura.dart';
import '../tema.dart';

/// Una fábula: el audio y el texto, juntos.
///
/// Es la primera pantalla de la app donde se escucha italiano de verdad —no
/// simplificado, no grabado para alumnos— con el texto delante. Escuchar sin
/// texto es ejercicio de oído; escuchar con texto es lo que de verdad enseña
/// palabras, porque se ve dónde termina una y empieza la otra.
///
/// **El renglón que suena se ilumina, si alguien marcó los tiempos.**
/// Marcarlos es trabajo a mano: hay que escuchar la fábula anotando en qué
/// segundo arranca cada verso. Las que todavía no están marcadas muestran el
/// texto quieto, que ya sirve para seguirlo con la vista.
///
/// **Acá no hay traducción, por ahora.** Se podía tocar una palabra y el
/// diccionario decía qué quería decir; Matías lo sacó —«ya no la quiero»—
/// porque lo que quiere es el español debajo de cada renglón, siempre a la
/// vista. Eso todavía no se puede acá: RenglonDeLectura sólo guarda el
/// italiano y los tiempos, así que el español no existe en esta pantalla ni
/// en los catálogos que la alimentan. Mientras tanto queda sin ninguna
/// ayuda, que es una decisión tomada sabiendo el costo y no un olvido.
///
/// El diccionario sigue en la app: lo usan el chat y el podcast.
class PantallaUnaLectura extends StatefulWidget {
  const PantallaUnaLectura({
    super.key,
    required this.lectura,
    required this.ruta,
    required this.reproductor,
    required this.alVolver,
    this.deQuien = '',
  });

  final Lectura lectura;

  /// Dónde quedó guardado el audio en el celular.
  final String ruta;

  final Reproductor reproductor;
  final VoidCallback alVolver;

  /// Quién firma lo que suena. Lo pone la pantalla bloqueada.
  final String deQuien;


  @override
  State<PantallaUnaLectura> createState() => _PantallaUnaLecturaState();
}

class _PantallaUnaLecturaState extends State<PantallaUnaLectura> {

  bool _sonando = false;
  bool _lenta = false;
  bool _abrio = false;
  String? _porQueNoSuena;

  /// Qué renglón se está diciendo. -1 es ninguno: antes del primer verso va
  /// la presentación de LibriVox, y al final el cierre.
  int _enElRenglon = -1;

  /// True mientras el lector lee el título, que en Pinocchio lo lee antes de
  /// empezar el cuento. Se ilumina como cualquier renglón: es la primera
  /// línea del capítulo, nada más que vive en el encabezado.
  bool _enElTitulo = false;

  StreamSubscription<Duration>? _siguiendo;
  StreamSubscription<void>? _esperandoElFinal;

  final ScrollController _scroll = ScrollController();

  /// Una clave por renglón, para poder preguntarle a cada uno dónde quedó
  /// dibujado. Calcularlo no sirve: un verso largo ocupa dos líneas y el
  /// error se va sumando.
  late final List<GlobalKey> _claves = [
    for (var i = 0; i < widget.lectura.renglones.length; i++) GlobalKey(),
  ];

  @override
  void initState() {
    super.initState();
    _prepararYArrancar();
  }

  @override
  void dispose() {
    _siguiendo?.cancel();
    _esperandoElFinal?.cancel();
    _scroll.dispose();
    // Pausar y no soltar: el reproductor es uno solo para toda la app.
    widget.reproductor.pausar();
    super.dispose();
  }

  /// Se entra a esta pantalla desde el play de la lista, así que arranca
  /// sonando: hacer tocar play otra vez sería pedir dos veces lo mismo.
  Future<void> _prepararYArrancar() async {
    final abrio = await widget.reproductor.cargarGuardado(
      widget.ruta,
      titulo: widget.lectura.titulo,
      deQuien: widget.deQuien,
    );
    if (!mounted) return;
    if (!abrio) {
      setState(() {
        _porQueNoSuena =
            widget.reproductor.porQueFallo ?? 'no se pudo abrir el audio';
      });
      return;
    }
    if (widget.lectura.sigueElAudio) {
      _siguiendo = widget.reproductor.porDonde.listen(_vaPor);
      _esperandoElFinal =
          widget.reproductor.termino.listen((_) => _seAcabo());
    }

    setState(() {
      _abrio = true;
      _sonando = true;
    });

    // Se empieza donde empieza la fábula, no donde empieza el archivo: antes
    // va la presentación de LibriVox, y en una fábula de minuto y medio son
    // dieciséis segundos de espera antes de lo que se vino a escuchar. Quien
    // quiera oírla puede volver con el botón de reiniciar.
    final empieza = widget.lectura.dondeEmpiezaDeVerdad;
    if (empieza != null) await widget.reproductor.irA(empieza);

    await widget.reproductor.reproducir();
  }

  void _vaPor(Duration donde) {
    if (!mounted) return;
    final enElTitulo = widget.lectura.tituloSuenaEn(donde);
    final cual = widget.lectura.cualSuena(donde);
    if (cual == _enElRenglon && enElTitulo == _enElTitulo) return;
    setState(() {
      _enElRenglon = cual;
      _enElTitulo = enElTitulo;
    });
    if (cual >= 0 && _sonando) _acercarA(cual);
  }

  void _seAcabo() {
    if (!mounted) return;
    setState(() {
      _sonando = false;
      _enElRenglon = -1;
      _enElTitulo = false;
    });
  }

  /// Deja a la vista el renglón que suena, a un tercio de la pantalla desde
  /// arriba: así se ve lo que ya se dijo y lo que viene.
  void _acercarA(int i) {
    final donde = _claves[i].currentContext;
    if (donde == null) return;
    // En un capítulo con dibujos, mientras el renglón se vea entero no se
    // mueve nada: si no, el dibujo se iba para arriba con la frase siguiente,
    // a los dos segundos de haber aparecido.
    if (widget.lectura.tieneDibujos &&
        !widget.lectura.renglones[i].tieneDibujo &&
        _seVeEntero(donde)) {
      return;
    }
    Scrollable.ensureVisible(
      donde,
      alignment: 0.35,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  /// Si el renglón está entero a la vista, con un poco de aire abajo.
  bool _seVeEntero(BuildContext donde) {
    final caja = donde.findRenderObject();
    if (caja == null || !_scroll.hasClients) return false;
    final ventana = RenderAbstractViewport.of(caja);
    final va = _scroll.offset;
    return va <= ventana.getOffsetToReveal(caja, 0).offset &&
        va >= ventana.getOffsetToReveal(caja, 1).offset + 24;
  }

  Future<void> _playOPausa() async {
    if (!_abrio) return;
    if (_sonando) {
      await widget.reproductor.pausar();
    } else {
      await widget.reproductor.reproducir();
    }
    if (mounted) setState(() => _sonando = !_sonando);
  }

  Future<void> _desdeElPrincipio() async {
    if (!_abrio) return;
    await widget.reproductor.irA(
      widget.lectura.dondeEmpiezaDeVerdad ?? Duration.zero,
    );
    if (!_sonando) {
      await widget.reproductor.reproducir();
      if (mounted) setState(() => _sonando = true);
    }
  }

  Future<void> _cambiarVelocidad() async {
    final lenta = !_lenta;
    await widget.reproductor.usarVelocidadLenta(lenta);
    if (!mounted) return;
    setState(() => _lenta = lenta);
  }

  @override
  Widget build(BuildContext context) {
    final lectura = widget.lectura;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cabecera(lectura: lectura, alVolver: widget.alVolver),
        if (_porQueNoSuena != null)
          _NoAbre(porQue: _porQueNoSuena!)
        else
          _Controles(
            sonando: _sonando,
            lenta: _lenta,
            alPlay: _playOPausa,
            alPrincipio: _desdeElPrincipio,
            alCambiarVelocidad: _cambiarVelocidad,
          ),
        const Divider(height: 1),
        Expanded(
          child: lectura.tieneTexto
              ? _ElTexto(
                  lectura: lectura,
                  renglones: lectura.renglones,
                  enElRenglon: _enElRenglon,
                  leyendoElTitulo: _enElTitulo,
                  claves: _claves,
                  scroll: _scroll,
                )
              : const _SinTexto(),
        ),
      ],
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.lectura, required this.alVolver});

  final Lectura lectura;
  final VoidCallback alVolver;

  @override
  Widget build(BuildContext context) {
    // Sin el título: el título es la primera línea del texto y se va para
    // arriba con el resto. Acá queda lo que tiene que estar siempre a mano,
    // que es la salida y cuánto dura.
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: alVolver,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Volver a la lista',
          ),
          Text(
            lectura.cuantoDura,
            style: const TextStyle(fontSize: 13, color: Tema.textoTenue),
          ),
        ],
      ),
    );
  }
}

class _Controles extends StatelessWidget {
  const _Controles({
    required this.sonando,
    required this.lenta,
    required this.alPlay,
    required this.alPrincipio,
    required this.alCambiarVelocidad,
  });

  final bool sonando;
  final bool lenta;
  final VoidCallback alPlay;
  final VoidCallback alPrincipio;
  final VoidCallback alCambiarVelocidad;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
      child: Row(
        children: [
          FilledButton.icon(
            onPressed: alPlay,
            icon: Icon(sonando ? Icons.pause : Icons.play_arrow),
            label: Text(sonando ? 'Pausar' : 'Escuchar'),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: alPrincipio,
            icon: const Icon(Icons.replay),
            tooltip: 'Desde el principio',
          ),
          const SizedBox(width: 4),
          // Para quien aprende, bajar la velocidad vale más que cualquier
          // otra cosa de esta pantalla.
          ChoiceChip(
            selected: lenta,
            onSelected: (_) => alCambiarVelocidad(),
            label: const Text('Lento'),
          ),
        ],
      ),
    );
  }
}

class _NoAbre extends StatelessWidget {
  const _NoAbre({required this.porQue});

  final String porQue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        'No se pudo abrir el audio, así que esta fábula se puede leer pero no '
        'escuchar. Motivo: $porQue',
        style: const TextStyle(fontSize: 12.5, color: Tema.textoTenue),
      ),
    );
  }
}

class _SinTexto extends StatelessWidget {
  const _SinTexto();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'De esta fábula no tenemos el texto.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: Tema.textoTenue),
        ),
      ),
    );
  }
}

/// El texto, con cada palabra tocable.
/// El título del capítulo, como primera línea del texto.
///
/// Se pinta igual que un renglón mientras el lector lo lee, porque es eso:
/// la primera línea, no un rótulo. En Pinocchio el lector dice "Capitolo
/// primo" y después el título entero, y recién ahí empieza el cuento.
class _ElTitulo extends StatelessWidget {
  const _ElTitulo({
    required this.titulo,
    required this.leyendolo,
  });

  final String titulo;

  /// Parte el título en palabras que se pueden tocar, igual que un renglón.
  final bool leyendolo;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: leyendolo ? Tema.verdeSuave : null,
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
      margin: const EdgeInsets.only(bottom: 14),
      child: Text(
        titulo,
        style: const TextStyle(
          fontSize: 19,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: Tema.titulo,
        ),
      ),
    );
  }
}

/// El dibujo de una escena, arriba de la frase que ilustra.
class _ElDibujo extends StatelessWidget {
  const _ElDibujo({required this.renglon});

  final RenglonDeLectura renglon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: ConstrainedBox(
          // Con tope de alto para que siempre quede lugar para el texto.
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.38,
          ),
          child: AspectRatio(
            aspectRatio: renglon.proporcion,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/tuky/${renglon.dibujo}',
                fit: BoxFit.cover,
                // Sin el dibujo, el cuento se lee y se escucha igual.
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ElTexto extends StatefulWidget {
  const _ElTexto({
    required this.lectura,
    required this.renglones,
    required this.enElRenglon,
    required this.leyendoElTitulo,
    required this.claves,
    required this.scroll,
  });

  /// Para el título, que va como primer renglón del texto.
  final Lectura lectura;
  final List<RenglonDeLectura> renglones;
  final int enElRenglon;

  /// True mientras el lector lee el título en voz alta.
  final bool leyendoElTitulo;
  final List<GlobalKey> claves;
  final ScrollController scroll;
  /// Se le pasa la palabra y el renglón entero. El renglón es lo que
  /// desambigua cuando hay que preguntarle al servidor: "lumicino" solo es
  /// "lucecita", y en "ridotto al lumicino" es "en las últimas".

  @override
  State<_ElTexto> createState() => _ElTextoState();
}

class _ElTextoState extends State<_ElTexto> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
      // El título adelante y el pie atrás, con el texto en el medio.
      itemCount: widget.renglones.length + 2,
      itemBuilder: (context, puesto) {
        // El título va adentro del texto y no en una barra fija arriba
        // porque es la primera línea del capítulo, no un rótulo: en un libro
        // está arriba de la página y se va cuando uno avanza. Clavado arriba
        // se quedaba a la vista todo el capítulo, ocupando lugar y
        // repitiendo algo que ya pasó.
        if (puesto == 0) {
          return _ElTitulo(
            titulo: widget.lectura.titulo,
            leyendolo: widget.leyendoElTitulo,
          );
        }

        final i = puesto - 1;
        if (i == widget.renglones.length) {
          return const SizedBox(height: 20);
        }

        final suena = i == widget.enElRenglon;
        final renglon = widget.renglones[i];

        final elRenglon = Container(
          // El que suena se pinta entero, de borde a borde: en un texto en
          // verso los renglones son cortos y desparejos, y subrayar solo las
          // palabras se pierde de vista.
          color: suena ? Tema.verdeSuave : null,
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
          margin: const EdgeInsets.only(bottom: 4),
          child: Text(
            renglon.texto,
            style: TextStyle(
              fontSize: 17,
              height: 1.4,
              fontWeight: suena ? FontWeight.w600 : FontWeight.w400,
              color: Tema.texto,
            ),
          ),
        );

        // El dibujo y su frase son un solo ítem, con una sola clave: así, al
        // acercarse a la frase, entran los dos en la pantalla.
        return Column(
          key: widget.claves[i],
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (renglon.tieneDibujo) _ElDibujo(renglon: renglon),
            elRenglon,
          ],
        );
      },
    );
  }
}
