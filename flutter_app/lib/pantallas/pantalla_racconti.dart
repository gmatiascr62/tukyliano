import 'dart:async';

import 'package:flutter/material.dart';

import '../datos/preferencias.dart';
import '../datos/repositorio_audio_racconti.dart';
import '../datos/repositorio_racconti.dart';
import '../datos/reproductor.dart';
import '../datos/voz.dart';
import '../modelos/racconto.dart';
import '../tema.dart';
import '../widgets/pastilla.dart';
import '../widgets/portada_racconto.dart';
import '../widgets/selector_de_voz.dart';

/// Cuentos para leer en italiano.
///
/// A diferencia de las otras secciones acá no hay puntaje ni respuestas: es
/// leer. El cuento se muestra entero, como cuento, y se toca el renglón que
/// no se entiende para ver la traducción y escucharla. Frase por frase con un
/// botón de "Siguiente" volvería a ser un ejercicio, y de esos ya hay tres.
class PantallaRacconti extends StatefulWidget {
  const PantallaRacconti({
    super.key,
    this.repositorio,
    this.voz,
    this.reproductor,
    this.audios,
    this.preferencias,
    this.bloqueados = const {},
    this.soloEstos,
    this.esteOrden = const [],
  });

  /// Qué obras mostrar, por id. Null las muestra todas.
  ///
  /// La Biblioteca la usa dos veces, con dos listas: los cuentos sueltos y
  /// los del viaje. Y deja afuera las novelas, que tienen su propio
  /// estante con el audio y los capítulos: acá quedarían dos veces, y
  /// encima la versión pobre, sin voz grabada y sin los dibujos de cada
  /// escena.
  final Set<String>? soloEstos;

  /// En qué orden, por id. Vacío deja el del catálogo, que va de más fácil
  /// a más difícil. El estante del viaje lo usa para ir en el orden de las
  /// ciudades, que es el del mapa y no el del nivel.
  final List<String> esteOrden;

  /// Los cuentos todavía cerrados: del id al motivo, que se muestra en la
  /// tarjeta ("Se abre al pasar la prueba de Olbia").
  ///
  /// Viene de afuera y no se calcula acá porque quien sabe qué prueba se
  /// aprobó es el camino, no la lista de cuentos.
  final Map<String, String> bloqueados;

  /// Inyectables para los tests.
  final RepositorioRacconti? repositorio;
  final Voz? voz;

  /// Para los cuentos que tienen voz grabada. Los que no, los sigue
  /// leyendo el motor del celular.
  final Reproductor? reproductor;
  final RepositorioAudioRacconti? audios;

  final Preferencias? preferencias;

  @override
  State<PantallaRacconti> createState() => _PantallaRaccontiState();
}

class _PantallaRaccontiState extends State<PantallaRacconti> {
  late final RepositorioRacconti _repositorio =
      widget.repositorio ?? RepositorioRacconti();
  late final Voz _voz = widget.voz ?? VozDelSistema();
  late final RepositorioAudioRacconti _audios =
      widget.audios ?? RepositorioAudioRacconti();
  late final Preferencias _preferencias =
      widget.preferencias ?? Preferencias();

  /// Si los cuentos se abren con la traducción puesta.
  ///
  /// Es la misma elección que la de Escuchar y se guarda en el mismo lado:
  /// el que sacó la traducción de un capítulo de Tuky no quiere volver a
  /// sacarla acá. Antes esto arrancaba siempre tapado y había que tocar
  /// renglón por renglón; Matías pidió lo contrario —«prefiero que esté
  /// siempre la traducción abajo»—, y tocar sigue sirviendo para taparla.
  bool _conTraduccion = Preferencias.traduccionPorOmision;

  List<Obra> _obras = const [];

  /// La obra elegida, cuando tiene capítulos y hay que elegir uno.
  Obra? _abierta;

  /// El capítulo (o el cuento suelto) que se está leyendo.
  Racconto? _abierto;

  bool _cargando = true;

  /// False cuando el celular no tiene la voz italiana instalada. Ahí no se
  /// habla: leer italiano con los sonidos de otro idioma enseña mal.
  bool _puedeHablar = false;

  @override
  void initState() {
    super.initState();
    _cargar();
    _mirarLosAudios();
    _mirarLaTraduccion();
  }

  @override
  void dispose() {
    _voz.callar();
    super.dispose();
  }

  /// Las que pidió la Biblioteca, en el orden que pidió.
  List<Obra> _elegidas(List<Obra> todas) {
    final cuales = widget.soloEstos;
    final elegidas = [
      for (final obra in todas)
        if (cuales == null || cuales.contains(obra.id)) obra,
    ];
    if (widget.esteOrden.isEmpty) return elegidas;
    final porId = {for (final o in elegidas) o.id: o};
    return [
      for (final id in widget.esteOrden)
        if (porId.containsKey(id)) porId[id]!,
    ];
  }

  Future<void> _cargar() async {
    await _repositorio.cargar();
    final puedeHablar = await _voz.preparar();
    if (!mounted) return;
    setState(() {
      _obras = _elegidas(_repositorio.datos.obras);
      _puedeHablar = puedeHablar;
      _cargando = false;
    });
  }

  /// Qué cuentos tienen voz grabada, leído aparte de la lista.
  ///
  /// Aparte y no en la misma cadena de awaits por lo mismo que la
  /// preferencia: si el archivo tardara o no contestara, la lista de
  /// cuentos no tiene por qué quedarse cargando. Sin él los cuentos se
  /// leen con el motor de voz, que es como estaban antes.
  Future<void> _mirarLosAudios() async {
    await _audios.cargar();
    if (!mounted || _audios.cuentos.isEmpty) return;
    setState(() {});
  }

  /// Igual que en Escuchar: la preferencia se lee aparte para que la lista
  /// de cuentos no dependa de que el archivo conteste. Arranca con lo de
  /// siempre y esto sólo la corrige.
  Future<void> _mirarLaTraduccion() async {
    final conTraduccion = await _preferencias.mostrarTraduccion();
    if (!mounted || conTraduccion == _conTraduccion) return;
    setState(() => _conTraduccion = conTraduccion);
  }

  /// Tocar una obra: si es un cuento suelto se abre para leer, y si tiene
  /// capítulos primero hay que elegir cuál.
  void _abrirObra(Obra obra) {
    setState(() {
      if (obra.tieneCapitulos) {
        _abierta = obra;
      } else {
        _abierto = obra.capitulos.first;
      }
    });
  }

  /// Guarda cómo quedó la traducción al usar «Mostrar todo» / «Ocultar
  /// todo»: ese botón es el interruptor de esta pantalla, y si no guardara
  /// nada el cuento siguiente volvería a abrirse como antes.
  void _cambiarTraduccion(bool mostrar) {
    if (mostrar == _conTraduccion) return;
    setState(() => _conTraduccion = mostrar);
    _preferencias.usarTraduccion(mostrar);
  }

  /// Volver desde la lectura: a los capítulos si venía de una obra, y a la
  /// lista si era un cuento suelto.
  void _cerrarLectura() {
    _voz.callar();
    setState(() => _abierto = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(
        child: Text(
          'Cargando cuentos...',
          style: TextStyle(fontSize: 16, color: Tema.textoTenue),
        ),
      );
    }

    final abierto = _abierto;
    if (abierto != null) {
      return _VistaRacconto(
        // Con clave para que cada cuento arranque de cero: sin ella Flutter
        // reusaba el estado del anterior y los renglones destapados de uno
        // seguían destapados en el otro.
        key: ValueKey(abierto.id),
        racconto: abierto,
        voz: _voz,
        reproductor: widget.reproductor,
        grabado: _audios.deCuento(abierto.id),
        puedeHablar: _puedeHablar,
        empezarRevelado: _conTraduccion,
        alCambiarTraduccion: _cambiarTraduccion,
        alVolver: _cerrarLectura,
      );
    }

    final abierta = _abierta;
    if (abierta != null) {
      return _VistaObra(
        obra: abierta,
        alVolver: () => setState(() => _abierta = null),
        alElegir: (capitulo) => setState(() => _abierto = capitulo),
      );
    }

    if (_obras.isEmpty) {
      return const Center(
        child: Text(
          'Todavía no hay cuentos cargados.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: Tema.textoTenue),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: _obras.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _TarjetaObra(
        obra: _obras[i],
        porQueCerrado: widget.bloqueados[_obras[i].id] ?? '',
        alTocar: () => _abrirObra(_obras[i]),
      ),
    );
  }
}

/// La tarjeta de la lista. Una novela entera es una sola: dice cuántos
/// capítulos tiene en vez de cuántas frases.
///
/// El cuento que tiene tapa ilustrada se muestra con la tapa sola, grande: el
/// título, el nivel y cuántas frases son ya están adentro del dibujo, así que
/// repetirlos al lado sería decir dos veces lo mismo.
class _TarjetaObra extends StatelessWidget {
  const _TarjetaObra({
    required this.obra,
    required this.alTocar,
    this.porQueCerrado = '',
  });

  final Obra obra;
  final VoidCallback alTocar;

  /// Por qué todavía no se puede leer. Vacío = se puede.
  final String porQueCerrado;

  bool get _cerrado => porQueCerrado.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (_cerrado) return _CuentoCerrado(obra: obra, porQue: porQueCerrado);

    final renglon = _Tarjeta(
      imagen: obra.imagen,
      foto: obra.fotoTapa,
      titulo: obra.titulo,
      subtitulo: obra.tituloEspanol,
      pastilla: 'Nivel ${obra.nivel}',
      detalle: obra.tieneCapitulos
          ? '${obra.capitulos.length} capítulos'
          : '${obra.cuantasLineas} frases',
      alTocar: alTocar,
    );

    if (obra.fotoPortada.isEmpty) return renglon;

    return Material(
      color: Tema.superficie,
      borderRadius: BorderRadius.circular(Tema.radio),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: FotoRacconto(
          nombre: obra.fotoPortada,
          ancho: double.infinity,
          fit: BoxFit.fitWidth,
          // Si la tapa no está en este APK, queda el renglón de siempre.
          respaldo: renglon,
        ),
      ),
    );
  }
}

/// Los capítulos de una obra, para elegir por dónde seguir.
class _VistaObra extends StatelessWidget {
  const _VistaObra({
    required this.obra,
    required this.alVolver,
    required this.alElegir,
  });

  final Obra obra;
  final VoidCallback alVolver;
  final ValueChanged<Racconto> alElegir;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        // El mismo encabezado que adentro del cuento: la tapa chica de la
        // obra al lado del título. Antes era la banda con el dibujo, que
        // ahora que la obra tiene foto quedaba mostrando la portada vieja.
        _Encabezado(
          imagen: obra.imagen,
          foto: obra.fotoTapa,
          titulo: obra.titulo,
          subtitulo: obra.tituloEspanol,
          alVolver: alVolver,
          tooltipVolver: 'Volver a los cuentos',
        ),
        const SizedBox(height: 8),
        Text(
          '${obra.capitulos.length} capítulos · '
          '${obra.cuantasLineas} frases en total',
          style: const TextStyle(fontSize: 12.5, color: Tema.textoTenue),
        ),
        const SizedBox(height: 10),
        Expanded(child: _capitulos()),
      ],
    );
  }

  /// Los capítulos, de a dos por renglón cuando tienen tapa propia.
  ///
  /// Las tapas son verticales y traen adentro el número, el título y cuántas
  /// frases son, así que a lo ancho de la pantalla ocuparían media pantalla
  /// cada una y habría que deslizar diez veces para ver la novela entera. De a
  /// dos entran cinco renglones y se leen como los lomos de una biblioteca.
  Widget _capitulos() {
    final conTapa = obra.capitulos.every((c) => c.fotoPortada.isNotEmpty);

    if (!conTapa) {
      return ListView.separated(
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: obra.capitulos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _renglon(i),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        // El alto de las tapas que vienen dibujadas.
        childAspectRatio: 298 / 489,
      ),
      itemCount: obra.capitulos.length,
      itemBuilder: (_, i) {
        final capitulo = obra.capitulos[i];
        return Material(
          color: Tema.superficie,
          borderRadius: BorderRadius.circular(Tema.radio),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => alElegir(capitulo),
            child: FotoRacconto(
              nombre: capitulo.fotoPortada,
              ancho: double.infinity,
              fit: BoxFit.cover,
              // Si la tapa no está en este APK, queda el renglón de siempre.
              respaldo: _renglon(i),
            ),
          ),
        );
      },
    );
  }

  Widget _renglon(int i) {
    final capitulo = obra.capitulos[i];
    return _Tarjeta(
      imagen: capitulo.imagen,
      foto: capitulo.fotoTapa,
      titulo: capitulo.titulo,
      subtitulo: capitulo.tituloEspanol,
      pastilla: '${i + 1}',
      detalle: '${capitulo.lineas.length} frases',
      alTocar: () => alElegir(capitulo),
    );
  }
}

/// El título de arriba con la flecha para volver. Lo comparten la lista de
/// capítulos y el cuento abierto.
class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.imagen,
    required this.foto,
    required this.titulo,
    required this.subtitulo,
    required this.alVolver,
    required this.tooltipVolver,
  });

  final String imagen;
  final String foto;
  final String titulo;
  final String subtitulo;
  final VoidCallback alVolver;
  final String tooltipVolver;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _BotonVolver(alVolver: alVolver, tooltip: tooltipVolver),
        PortadaRacconto(imagen: imagen, foto: foto, lado: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: Tema.titulo,
                ),
              ),
              Text(
                subtitulo,
                style: const TextStyle(fontSize: 13, color: Tema.textoTenue),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La flecha de atrás, igual en las tres pantallas.
class _BotonVolver extends StatelessWidget {
  const _BotonVolver({required this.alVolver, required this.tooltip});

  final VoidCallback alVolver;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: alVolver,
      icon: const Icon(Icons.arrow_back, color: Tema.verdeOscuro),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.imagen,
    required this.foto,
    required this.titulo,
    required this.subtitulo,
    required this.pastilla,
    required this.detalle,
    required this.alTocar,
  });

  final String imagen;
  final String foto;
  final String titulo;
  final String subtitulo;
  final String pastilla;
  final String detalle;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Tema.superficie,
      borderRadius: BorderRadius.circular(Tema.radio),
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(Tema.radio),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Tema.radio),
            border: Border.all(color: Tema.borde),
          ),
          child: Row(
            children: [
              PortadaRacconto(imagen: imagen, foto: foto),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Tema.titulo,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitulo,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Tema.textoTenue,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Pastilla(texto: pastilla),
                  const SizedBox(height: 5),
                  Text(
                    detalle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Tema.textoTenue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El cuento abierto.
class _VistaRacconto extends StatefulWidget {
  const _VistaRacconto({
    super.key,
    required this.racconto,
    required this.voz,
    required this.puedeHablar,
    required this.alVolver,
    this.reproductor,
    this.grabado,
    this.empezarRevelado = true,
    this.alCambiarTraduccion,
  });

  final Racconto racconto;
  final Voz voz;

  /// La voz grabada de este cuento, si la tiene, y con qué reproducirla.
  /// Sin ellas se lee con el motor del celular, como antes.
  final Reproductor? reproductor;
  final CuentoGrabado? grabado;

  /// Si el celular tiene instalada la voz italiana. No alcanza por sí
  /// sola: un cuento grabado se escucha igual sin ella.
  final bool puedeHablar;

  final VoidCallback alVolver;

  /// Si el cuento se abre con la traducción de todos los renglones a la
  /// vista. Tocar un renglón la tapa igual, uno por uno.
  final bool empezarRevelado;

  /// Avisa cómo quedó la traducción al usar «Mostrar todo» / «Ocultar
  /// todo», para que se guarde. Null no guarda nada.
  final void Function(bool mostrar)? alCambiarTraduccion;

  @override
  State<_VistaRacconto> createState() => _VistaRaccontoState();
}

class _VistaRaccontoState extends State<_VistaRacconto> {
  /// Si se ve el castellano debajo de cada renglón.
  ///
  /// Es un solo interruptor para el cuento entero, el mismo que tienen las
  /// novelas y guardado en el mismo lado. Antes se destapaba renglón por
  /// renglón; Matías pidió que funcionara igual que allá, y tiene razón:
  /// que la misma ayuda se prenda de dos maneras distintas según en qué
  /// pantalla estés es una diferencia que no significa nada.
  late bool _conTraduccion = widget.empezarRevelado;

  bool _vocabularioAbierto = false;
  bool _lenta = false;
  bool _sonando = false;

  /// Si el mp3 del cuento ya se abrió.
  bool _audioListo = false;

  /// Qué renglón se está diciendo. -1 es ninguno.
  int _enElRenglon = -1;

  StreamSubscription<Duration>? _siguiendo;
  StreamSubscription<void>? _esperandoElFinal;

  final ScrollController _scroll = ScrollController();

  /// Una clave por renglón, para preguntarle a cada uno dónde quedó
  /// dibujado. Calcularlo no sirve: una frase larga ocupa dos líneas y el
  /// error se va sumando.
  late final List<GlobalKey> _claves = [
    for (var i = 0; i < widget.racconto.lineas.length; i++) GlobalKey(),
  ];

  /// Si este cuento tiene voz grabada y con qué reproducirla.
  bool get _hayGrabacion =>
      widget.grabado != null && widget.reproductor != null;

  @override
  void initState() {
    super.initState();
    // Se abre sonando, como las novelas. Se entró a escuchar un cuento de
    // treinta segundos: hacer tocar play primero es un paso que no decide
    // nada. El que vino sólo a leer pausa, y el texto está igual.
    if (_hayGrabacion) _arrancar();
  }

  @override
  void dispose() {
    _siguiendo?.cancel();
    _esperandoElFinal?.cancel();
    _scroll.dispose();
    // Pausar y no soltar: el reproductor es uno solo para toda la app.
    widget.reproductor?.pausar();
    widget.voz.callar();
    super.dispose();
  }

  Future<void> _arrancar() async {
    final reproductor = widget.reproductor!;
    _audioListo = await reproductor.cargar(
      widget.grabado!.archivo,
      titulo: widget.racconto.titulo,
      deQuien: 'Racconti',
    );
    if (!mounted || !_audioListo) return;

    _siguiendo = reproductor.porDonde.listen(_vaPor);
    _esperandoElFinal = reproductor.termino.listen((_) => _seAcabo());
    setState(() => _sonando = true);
    await reproductor.reproducir();
  }

  /// Qué renglón suena en este momento, y lo deja a la vista.
  void _vaPor(Duration donde) {
    if (!mounted) return;
    final cual = widget.grabado!.cualSuena(donde);
    if (cual == _enElRenglon) return;
    setState(() => _enElRenglon = cual);
    if (cual >= 0 && _sonando) _acercarA(cual);
  }

  void _seAcabo() {
    if (!mounted) return;
    setState(() {
      _sonando = false;
      _enElRenglon = -1;
    });
  }

  /// Deja a la vista el renglón que suena, a un tercio de la pantalla
  /// desde arriba: así se ve lo que ya se dijo y lo que viene.
  void _acercarA(int i) {
    final donde = _claves[i].currentContext;
    if (donde == null) return;
    Scrollable.ensureVisible(
      donde,
      alignment: 0.35,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<void> _playOPausa() async {
    final reproductor = widget.reproductor;
    if (!_audioListo || reproductor == null) return;
    if (_sonando) {
      await reproductor.pausar();
    } else {
      await reproductor.reproducir();
    }
    if (mounted) setState(() => _sonando = !_sonando);
  }

  Future<void> _desdeElPrincipio() async {
    final reproductor = widget.reproductor;
    if (!_audioListo || reproductor == null) return;
    await reproductor.irA(Duration.zero);
    if (!_sonando) {
      await reproductor.reproducir();
      if (mounted) setState(() => _sonando = true);
    }
  }

  /// Tocar un renglón manda el audio ahí y sigue desde ahí.
  ///
  /// Antes tapaba y destapaba su traducción, que ahora la maneja el
  /// interruptor de arriba. Esto es más útil y es lo que uno espera de un
  /// texto que va sonando: volver a la frase que no entendiste.
  Future<void> _tocarLinea(int i) async {
    final reproductor = widget.reproductor;
    final donde = widget.grabado?.donde(i);

    if (donde == null || reproductor == null || !_audioListo) {
      // Sin grabación queda lo de siempre: lo dice el motor del celular.
      if (widget.puedeHablar) {
        widget.voz.decir(widget.racconto.lineas[i].italiano);
      }
      return;
    }

    setState(() {
      _enElRenglon = i;
      _sonando = true;
    });
    await reproductor.irA(donde.$1);
    await reproductor.reproducir();
  }

  void _cambiarTraduccion() {
    final mostrar = !_conTraduccion;
    setState(() => _conTraduccion = mostrar);
    widget.alCambiarTraduccion?.call(mostrar);
  }

  Future<void> _cambiarVelocidad() async {
    final lenta = !_lenta;
    await widget.voz.usarVelocidadLenta(lenta);
    await widget.reproductor?.usarVelocidadLenta(lenta);
    if (!mounted) return;
    setState(() => _lenta = lenta);
  }

  Future<void> _cambiarVoz(VozItaliana voz) async {
    await widget.voz.usarVoz(voz);
    if (!mounted) return;
    // Se dice el nombre para escuchar en el acto cómo suena la elegida.
    await widget.voz.decir(voz.nombre);
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final racconto = widget.racconto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        _Encabezado(
          imagen: racconto.imagen,
          foto: racconto.fotoTapa,
          titulo: racconto.titulo,
          subtitulo: racconto.tituloEspanol,
          alVolver: widget.alVolver,
          tooltipVolver: racconto.esCapitulo
              ? 'Volver a los capítulos'
              : 'Volver a los cuentos',
        ),
        const SizedBox(height: 6),
        _ayuda(),
        const SizedBox(height: 8),
        _controles(),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < racconto.lineas.length; i++)
                  _Linea(
                    key: _claves[i],
                    linea: racconto.lineas[i],
                    foto: racconto.fotoDeLinea(i),
                    conTraduccion: _conTraduccion,
                    suena: i == _enElRenglon,
                    alTocar: () => _tocarLinea(i),
                  ),
                if (racconto.vocabulario.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _vocabulario(racconto),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Los botones de abajo del título: los mismos que en una novela.
  ///
  /// Los de reproducir sólo si hay algo que reproducir. El interruptor de
  /// la traducción va siempre: no depende del audio, y un cuento sin
  /// grabar se lee igual y también se quiere leer sin el castellano.
  Widget _controles() {
    // Wrap y no Row: los cuatro no entran en un celular angosto, y menos
    // con la letra grande. En una fila se desbordaban; así el que no
    // entra baja al renglón de abajo y se sigue pudiendo tocar. Correrla
    // de costado sería peor: el interruptor de la traducción quedaría
    // escondido hasta que a alguien se le ocurra deslizar.
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_hayGrabacion) ...[
          FilledButton.icon(
            onPressed: _audioListo ? _playOPausa : null,
            icon: Icon(_sonando ? Icons.pause : Icons.play_arrow),
            label: Text(_sonando ? 'Pausar' : 'Escuchar'),
          ),
          IconButton(
            onPressed: _audioListo ? _desdeElPrincipio : null,
            icon: const Icon(Icons.replay),
            tooltip: 'Desde el principio',
          ),
          ChoiceChip(
            selected: _lenta,
            onSelected: (_) => _cambiarVelocidad(),
            label: const Text('Lento'),
          ),
        ],
        // Sin grabación manda el motor del celular: ahí sí tiene sentido
        // elegir cuál de sus voces habla y a qué velocidad. Con grabación
        // la voz es la del mp3 y el selector prometería cambiar algo que
        // no cambia.
        if (!_hayGrabacion) ...[
          if (widget.voz.voces.length > 1)
            SelectorDeVoz(
              voces: widget.voz.voces,
              elegida: widget.voz.vozElegida ?? widget.voz.voces.first,
              alElegir: _cambiarVoz,
            ),
          if (widget.puedeHablar)
            Pastilla(
              texto: 'Lento',
              icono: Icons.slow_motion_video,
              activa: _lenta,
              alTocar: _cambiarVelocidad,
            ),
        ],
        ChoiceChip(
          selected: _conTraduccion,
          onSelected: (_) => _cambiarTraduccion(),
          label: const Text('Traducción'),
          tooltip: _conTraduccion
              ? 'Sacar la traducción'
              : 'Mostrar la traducción',
        ),
      ],
    );
  }

  /// La línea de abajo del título: qué hacer con esta pantalla.
  ///
  /// Cambia según haya grabación o no, porque lo que se puede hacer es
  /// distinto. El cartel de la voz italiana sólo sale cuando de verdad
  /// hace falta: un cuento grabado se escucha igual sin ella, y mandar a
  /// instalar algo que no cambia nada es peor que no decir nada.
  Widget _ayuda() {
    final que = switch ((_hayGrabacion, widget.puedeHablar)) {
      (true, _) => 'Tocá un renglón para volver a esa parte del audio',
      (_, true) => 'Tocá un renglón para escucharlo',
      _ => 'Para escuchar los renglones, instalá la voz italiana en '
          'Ajustes → Idiomas → Texto a voz.',
    };
    return Text(
      que,
      style: const TextStyle(
        fontSize: 12.5,
        height: 1.3,
        color: Tema.textoTenue,
      ),
    );
  }

  /// Las palabras nuevas, plegadas. Son las que frenan de verdad: una frase
  /// entera se adivina por contexto, una palabra suelta no.
  Widget _vocabulario(Racconto racconto) {
    return Container(
      decoration: BoxDecoration(
        color: Tema.verdeSuave,
        borderRadius: BorderRadius.circular(Tema.radio),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _vocabularioAbierto = !_vocabularioAbierto),
            borderRadius: BorderRadius.circular(Tema.radio),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Vocabulario (${racconto.vocabulario.length})',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Tema.verdeOscuro,
                      ),
                    ),
                  ),
                  Icon(
                    _vocabularioAbierto
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: Tema.verdeOscuro,
                  ),
                ],
              ),
            ),
          ),
          if (_vocabularioAbierto)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                children: [
                  for (final palabra in racconto.vocabulario)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              palabra.italiano,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Tema.titulo,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              palabra.espanol,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: Tema.textoTenue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({
    super.key,
    required this.linea,
    required this.foto,
    required this.conTraduccion,
    required this.suena,
    required this.alTocar,
  });

  final LineaRacconto linea;

  /// El cuadro que ilustra este renglón, o vacío. Va arriba del texto: primero
  /// se ve la escena y después se lee la frase, como en un cuento ilustrado.
  final String foto;

  /// Si se ve el castellano debajo. Lo decide el interruptor de arriba,
  /// para el cuento entero: antes era renglón por renglón.
  final bool conTraduccion;

  /// Si es el que se está diciendo ahora.
  final bool suena;

  /// Manda el audio a este renglón.
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: alTocar,
      borderRadius: BorderRadius.circular(Tema.radioChico),
      child: Container(
        // El que suena se pinta entero, igual que en las novelas: son
        // renglones cortos y subrayar sólo las palabras se pierde.
        color: suena ? Tema.verdeSuave : null,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Más aire arriba que abajo: así el cuadro se lee pegado a la
            // frase que ilustra y no a la anterior.
            if (foto.isNotEmpty) ...[
              const SizedBox(height: 12),
              FotoDelCuento(nombre: foto),
              const SizedBox(height: 5),
            ],
            Text(
              linea.italiano,
              style: TextStyle(
                fontSize: 18,
                height: 1.45,
                color: Tema.texto,
                fontWeight: suena ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (conTraduccion) ...[
              const SizedBox(height: 3),
              Text(
                linea.espanol,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.35,
                  color: Tema.verdeOscuro,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// La tarjeta de un cuento que todavía no se abrió.
///
/// Se muestra, no se esconde: saber que está y qué hay que hacer para
/// llegar es parte de lo que empuja a seguir. Esconderlo sería lo mismo
/// que no tenerlo.
class _CuentoCerrado extends StatelessWidget {
  const _CuentoCerrado({required this.obra, required this.porQue});

  final Obra obra;
  final String porQue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF1EE),
        borderRadius: BorderRadius.circular(Tema.radio),
        border: Border.all(color: Tema.borde),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFDDE3E0),
              borderRadius: BorderRadius.circular(Tema.radioChico),
            ),
            child: const Icon(
              Icons.lock_rounded,
              color: Color(0xFF8D9A94),
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  obra.titulo,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8D9A94),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  porQue,
                  style: const TextStyle(fontSize: 13, color: Tema.textoTenue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
