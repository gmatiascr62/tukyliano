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
/// **El castellano va debajo de cada renglón, más chico.** Antes se podía
/// tocar una palabra y el diccionario decía qué quería decir; Matías lo sacó
/// —«ya no la quiero»— porque lo que quería era esto: la traducción siempre a
/// la vista, sin tener que pedirla palabra por palabra. Arriba queda el
/// interruptor para sacarla, y la elección se guarda.
///
/// Sólo está donde el catálogo la trae. Las dos novelas sí —el texto sale de
/// racconti.json, que viene traducido renglón por renglón— y Pinocchio y las
/// fábulas todavía no.
///
/// El diccionario sigue en la app: lo usa el chat.
class PantallaUnaLectura extends StatefulWidget {
  const PantallaUnaLectura({
    super.key,
    required this.lectura,
    required this.ruta,
    required this.reproductor,
    required this.alVolver,
    this.deQuien = '',
    this.mostrarTraduccion = true,
    this.alCambiarTraduccion,
    this.alBajarElAudio,
  });

  final Lectura lectura;

  /// Dónde quedó guardado el audio en el celular. Vacío cuando todavía no
  /// se bajó: ahí el capítulo se abre igual y se lee, y el audio se pide
  /// recién al tocar «Escuchar».
  final String ruta;

  final Reproductor reproductor;
  final VoidCallback alVolver;

  /// Quién firma lo que suena. Lo pone la pantalla bloqueada.
  final String deQuien;

  /// Si se ve el castellano debajo de cada renglón.
  ///
  /// Lo manda la lista y no se guarda acá porque la elección es de la app
  /// entera: si se sale de un capítulo y se entra a otro, tiene que seguir
  /// como estaba.
  final bool mostrarTraduccion;

  /// Avisa que se tocó el interruptor, para que la lista lo guarde. Null
  /// deja el interruptor igual pero sin guardar nada.
  final void Function(bool mostrar)? alCambiarTraduccion;

  /// Baja el audio y devuelve dónde quedó, o null si no se pudo.
  ///
  /// Existe para que leer no cueste datos. Antes había que bajar el mp3
  /// para que el capítulo abriera, así que sin señal no se podía ni leer
  /// una novela que viaja entera adentro del APK. Ahora el texto está
  /// desde el primer toque y los megas se gastan cuando alguien pide oírlo.
  final Future<String?> Function()? alBajarElAudio;

  @override
  State<PantallaUnaLectura> createState() => _PantallaUnaLecturaState();
}

class _PantallaUnaLecturaState extends State<PantallaUnaLectura> {
  bool _sonando = false;
  bool _lenta = false;
  bool _abrio = false;
  bool _bajando = false;
  String? _porQueNoSuena;

  /// Dónde está el audio. Vacío mientras no se haya bajado.
  late String _ruta = widget.ruta;

  /// Si hay forma de escuchar esto: el audio ya está, o se puede pedir.
  bool get _sePuedeEscuchar =>
      _ruta.isNotEmpty || widget.alBajarElAudio != null;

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
    // Con el audio ya bajado arranca sonando, como siempre: se entró desde
    // el play de la lista y hacer tocar play otra vez sería pedir dos veces
    // lo mismo. Sin bajar no suena nada todavía; se abre el texto y listo.
    if (_ruta.isNotEmpty) _prepararYArrancar();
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

  Future<void> _prepararYArrancar() async {
    final abrio = await widget.reproductor.cargarGuardado(
      _ruta,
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
      _esperandoElFinal = widget.reproductor.termino.listen((_) => _seAcabo());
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
    if (widget.lectura.renglones[i].tieneDibujo) {
      // El dibujo y su frase son un ítem solo, y con la traducción debajo ese
      // ítem llega a ser más alto que la pantalla. Centrarlo entonces deja el
      // dibujo cortado arriba —que es justo lo que se vino a ver—, así que se
      // arrima desde arriba: primero la escena y debajo la frase, como en un
      // cuento ilustrado.
      Scrollable.ensureVisible(
        donde,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      return;
    }
    if (widget.lectura.tieneDibujos) {
      if (_seVeEntero(donde)) return;
      // Y cuando sí hay que moverse, se mueve lo mínimo para que la frase
      // entre, en vez de centrarla: centrarla empuja el dibujo fuera de la
      // pantalla. Con la traducción debajo de cada renglón los bloques son
      // más altos y eso pasaba seguido —el dibujo del capítulo 3 se iba a
      // la frase siguiente, dos segundos después de aparecer—, así que acá
      // conviene que lo nuevo entre por abajo y lo de arriba se quede.
      Scrollable.ensureVisible(
        donde,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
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
    if (!_abrio) {
      await _bajarYArrancar();
      return;
    }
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

  /// Baja el audio y lo pone a sonar. Es lo que hace «Escuchar» la primera
  /// vez, cuando el capítulo se abrió para leer y el mp3 todavía no está.
  Future<void> _bajarYArrancar() async {
    final bajar = widget.alBajarElAudio;
    if (bajar == null || _bajando) return;
    setState(() {
      _bajando = true;
      _porQueNoSuena = null;
    });
    final donde = await bajar();
    if (!mounted) return;
    if (donde == null) {
      setState(() {
        _bajando = false;
        _porQueNoSuena = 'no se pudo bajar el audio';
      });
      return;
    }
    setState(() {
      _bajando = false;
      _ruta = donde;
    });
    await _prepararYArrancar();
  }

  void _cambiarTraduccion() {
    widget.alCambiarTraduccion?.call(!widget.mostrarTraduccion);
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
        _Cabecera(
          lectura: lectura,
          alVolver: widget.alVolver,
          // Arriba y no abajo con el play: es una elección de cómo se lee,
          // no de cómo suena, y acá sobra lugar. Abajo, en un celular
          // angosto, la fila no cerraba y el interruptor quedaba fuera de
          // pantalla hasta que alguien la corriera de costado. Y sin audio
          // la cabecera sigue estando, así que no se pierde.
          traduccion: lectura.tieneTraduccion
              ? _ChipTraduccion(
                  puesta: widget.mostrarTraduccion,
                  alTocar: _cambiarTraduccion,
                )
              : null,
        ),
        _Controles(
          sonando: _sonando,
          lenta: _lenta,
          bajando: _bajando,
          alPlay: _sePuedeEscuchar ? _playOPausa : null,
          alPrincipio: _abrio ? _desdeElPrincipio : null,
          alCambiarVelocidad: _abrio ? _cambiarVelocidad : null,
          // Lo que haya que decir debajo de los botones: por qué no suena,
          // o cuánto costaría bajarlo.
          aviso: switch ((_porQueNoSuena, _abrio || _bajando)) {
            (final String porQue, _) =>
              'No se pudo escuchar: $porQue. Leer funciona igual, y el '
                  'botón vuelve a intentarlo.',
            (_, true) => '',
            _ =>
              'El audio pesa ${lectura.cuantoPesa} y todavía no está '
                  'bajado. Leer no gasta datos.',
          },
        ),
        const Divider(height: 1),
        Expanded(
          child: lectura.tieneTexto
              ? _ElTexto(
                  lectura: lectura,
                  renglones: lectura.renglones,
                  enElRenglon: _enElRenglon,
                  leyendoElTitulo: _enElTitulo,
                  conTraduccion: widget.mostrarTraduccion,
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
  const _Cabecera({
    required this.lectura,
    required this.alVolver,
    this.traduccion,
  });

  final Lectura lectura;
  final VoidCallback alVolver;

  /// El interruptor de la traducción, o null donde no hay traducción.
  final Widget? traduccion;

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
          if (traduccion != null) ...[const Spacer(), traduccion!],
        ],
      ),
    );
  }
}

class _Controles extends StatelessWidget {
  const _Controles({
    required this.sonando,
    required this.lenta,
    required this.bajando,
    required this.aviso,
    required this.alPlay,
    required this.alPrincipio,
    required this.alCambiarVelocidad,
  });

  final bool sonando;
  final bool lenta;

  /// True mientras se baja el audio que se acaba de pedir.
  final bool bajando;

  /// El renglón de abajo: por qué no suena, o cuánto pesa el audio que
  /// falta bajar. Vacío cuando no hay nada que decir.
  final String aviso;

  /// Null cuando el botón no tiene nada que hacer: así queda apagado en vez
  /// de prometer algo que no pasa.
  final VoidCallback? alPlay;
  final VoidCallback? alPrincipio;
  final VoidCallback? alCambiarVelocidad;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FilledButton.icon(
                onPressed: bajando ? null : alPlay,
                icon: bajando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        sonando
                            ? Icons.pause
                            : (aviso.isEmpty
                                  ? Icons.play_arrow
                                  : Icons.download),
                      ),
                label: Text(switch ((bajando, sonando)) {
                  (true, _) => 'Bajando…',
                  (_, true) => 'Pausar',
                  _ => 'Escuchar',
                }),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: alPrincipio,
                icon: const Icon(Icons.replay),
                tooltip: 'Desde el principio',
              ),
              const SizedBox(width: 4),
              // Para quien aprende, bajar la velocidad vale más que
              // cualquier otra cosa de esta pantalla.
              ChoiceChip(
                selected: lenta,
                onSelected: alCambiarVelocidad == null
                    ? null
                    : (_) => alCambiarVelocidad!(),
                label: const Text('Lento'),
              ),
            ],
          ),
          // Abajo y no adentro del botón: ahí la frase no entraba en un
          // celular angosto y la fila se desbordaba. Y tiene que decirse en
          // algún lado, porque el que toca Escuchar gasta sus datos.
          if (aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                aviso,
                style: const TextStyle(fontSize: 12, color: Tema.textoTenue),
              ),
            ),
        ],
      ),
    );
  }
}

/// El interruptor que pone y saca el castellano.
///
/// Es un ChoiceChip y no un Switch con rótulo para que se parezca al de
/// "Lento", que está al lado y hace lo mismo: prender o apagar una ayuda.
class _ChipTraduccion extends StatelessWidget {
  const _ChipTraduccion({required this.puesta, required this.alTocar});

  final bool puesta;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: puesta,
      onSelected: (_) => alTocar(),
      label: const Text('Traducción'),
      tooltip: puesta ? 'Sacar la traducción' : 'Mostrar la traducción',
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
  const _ElTitulo({required this.titulo, required this.leyendolo});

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
    required this.conTraduccion,
    required this.claves,
    required this.scroll,
  });

  /// Para el título, que va como primer renglón del texto.
  final Lectura lectura;
  final List<RenglonDeLectura> renglones;
  final int enElRenglon;

  /// True mientras el lector lee el título en voz alta.
  final bool leyendoElTitulo;

  /// Si se ve el castellano debajo de cada renglón.
  final bool conTraduccion;

  final List<GlobalKey> claves;
  final ScrollController scroll;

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

        final muestraElCastellano =
            widget.conTraduccion && renglon.tieneTraduccion;

        final elRenglon = Container(
          // El que suena se pinta entero, de borde a borde: en un texto en
          // verso los renglones son cortos y desparejos, y subrayar solo las
          // palabras se pierde de vista.
          color: suena ? Tema.verdeSuave : null,
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
          // Con traducción hace falta más aire entre renglones: si no, el
          // castellano de uno queda tan cerca del italiano del que sigue
          // como del suyo, y no se sabe de cuál es.
          margin: EdgeInsets.only(bottom: muestraElCastellano ? 10 : 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                renglon.texto,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.4,
                  fontWeight: suena ? FontWeight.w600 : FontWeight.w400,
                  color: Tema.texto,
                ),
              ),
              // Más chica y en verde, igual que en los racconti: así se lee
              // primero el italiano y el castellano queda de apoyo, que es
              // para lo que está. Del mismo tamaño competiría.
              if (muestraElCastellano)
                Text(
                  renglon.traduccion,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: Tema.verdeOscuro,
                  ),
                ),
            ],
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
