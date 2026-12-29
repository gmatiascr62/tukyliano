import 'package:flutter/material.dart';
import 'constantes.dart';
import 'datos/actualizacion.dart';
import 'datos/android.dart';
import 'datos/audio_de_fondo.dart';
import 'datos/escucha.dart';
import 'datos/repositorio_articoli.dart';
import 'datos/repositorio_frases.dart';
import 'datos/repositorio_particelle.dart';
import 'datos/repositorio_preposizioni.dart';
import 'datos/repositorio_racconti.dart';
import 'datos/invitacion.dart';
import 'datos/avisos.dart';
import 'datos/progreso.dart';
import 'datos/repositorio_percorso.dart';
import 'datos/reproductor.dart';
import 'datos/repositorio_verbos.dart';
import 'datos/voz.dart';
import 'ia/servidor.dart';
import 'modelos/destino.dart';
import 'modelos/percorso.dart';
import 'modelos/seccion.dart';
import 'modelos/verbo.dart';
import 'pantallas/pantalla_album.dart';
import 'pantallas/pantalla_articoli.dart';
import 'pantallas/pantalla_ciudad.dart';
import 'pantallas/pantalla_mapa.dart';
import 'pantallas/pantalla_conversacion.dart';
import 'pantallas/pantalla_frases.dart';
import 'pantallas/pantalla_gramatica.dart';
import 'pantallas/pantalla_leccion.dart';
import 'pantallas/pantalla_preposizioni.dart';
import 'pantallas/pantalla_biblioteca.dart';
import 'pantallas/pantalla_radio.dart';
import 'pantallas/pantalla_pronunciacion.dart';
import 'pantallas/pantalla_quiz.dart';
import 'pantallas/pantalla_seleccion.dart';
import 'pantallas/pantalla_particella.dart';
import 'pantallas/pantalla_via.dart';
import 'tema.dart';
import 'widgets/aviso_actualizacion.dart';
import 'widgets/encabezado.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lo que hace que el podcast y la radio sigan sonando con la pantalla
  // bloqueada. Si falla, la app arranca igual y lo avisa adentro.
  await AudioDeFondo.prender();
  await Android.preguntarSiPuedeNotificar();

  runApp(const TukylianoApp());
}

class TukylianoApp extends StatelessWidget {
  const TukylianoApp({
    super.key,
    this.servidor,
    this.repositorio,
    this.frasesLocales,
    this.articoli,
    this.preposizioni,
    this.racconti,
    this.camino,
    this.via,
    this.invitacion,
    this.ci,
    this.ne,
    this.voz,
    this.escucha,
    this.progreso,
    this.actualizacion,
    this.reproductor,
    this.avisos,
  });

  /// Inyectables para los tests; en la app real se usan los de verdad.
  final Servidor? servidor;
  final RepositorioVerbos? repositorio;
  final RepositorioFrases? frasesLocales;
  final RepositorioArticoli? articoli;
  final RepositorioPreposizioni? preposizioni;
  final RepositorioRacconti? racconti;
  final RepositorioPercorso? camino;
  final RepositorioParticelle? via;
  final Invitacion? invitacion;
  final RepositorioParticelle? ci;
  final RepositorioParticelle? ne;
  final Voz? voz;
  final Escucha? escucha;
  final Progreso? progreso;
  final Actualizacion? actualizacion;
  final Reproductor? reproductor;
  final Avisos? avisos;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: nombreDeLaApp,
      debugShowCheckedModeBanner: false,
      theme: Tema.datos,
      home: PantallaPrincipal(
        servidor: servidor,
        repositorio: repositorio,
        frasesLocales: frasesLocales,
        articoli: articoli,
        preposizioni: preposizioni,
        racconti: racconti,
        camino: camino,
        via: via,
        invitacion: invitacion,
        ci: ci,
        ne: ne,
        voz: voz,
        escucha: escucha,
        progreso: progreso,
        actualizacion: actualizacion,
        reproductor: reproductor,
        avisos: avisos,
      ),
    );
  }
}

/// Contenedor con la barra de navegación fija arriba y la sección elegida
/// debajo. Equivale al ScreenManager de la app Kivy.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({
    super.key,
    this.reproductor,
    this.servidor,
    this.repositorio,
    this.frasesLocales,
    this.articoli,
    this.preposizioni,
    this.racconti,
    this.camino,
    this.via,
    this.invitacion,
    this.ci,
    this.ne,
    this.voz,
    this.escucha,
    this.progreso,
    this.actualizacion,
    this.avisos,
  });

  final Servidor? servidor;
  final RepositorioVerbos? repositorio;
  final RepositorioFrases? frasesLocales;
  final RepositorioArticoli? articoli;
  final RepositorioPreposizioni? preposizioni;
  final RepositorioRacconti? racconti;
  final RepositorioPercorso? camino;
  final RepositorioParticelle? via;
  final Invitacion? invitacion;
  final RepositorioParticelle? ci;
  final RepositorioParticelle? ne;
  final Voz? voz;
  final Escucha? escucha;
  final Progreso? progreso;
  final Actualizacion? actualizacion;
  final Reproductor? reproductor;
  final Avisos? avisos;

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal>
    with WidgetsBindingObserver {
  late final RepositorioVerbos _repositorio =
      widget.repositorio ?? RepositorioVerbos();
  late final RepositorioFrases _frasesLocales =
      widget.frasesLocales ?? RepositorioFrases();
  late final RepositorioArticoli _articoli =
      widget.articoli ?? RepositorioArticoli();
  late final RepositorioPreposizioni _preposizioni =
      widget.preposizioni ?? RepositorioPreposizioni();
  late final RepositorioPercorso _camino =
      widget.camino ?? RepositorioPercorso();

  /// La ciudad del camino que está abierta, por id. Null = se ve el mapa.
  String? _ciudad;

  /// La lección que se está haciendo. Se guarda entera y no por id porque
  /// es lo único que la pantalla necesita.
  Leccion? _leccion;

  /// True cuando se tocó al perrito y se está mirando el álbum del viaje.
  bool _album = false;

  Ciudad? get _ciudadAbierta {
    final cual = _ciudad;
    if (cual == null) return null;
    for (final ciudad in _camino.camino.ciudades) {
      if (ciudad.id == cual) return ciudad;
    }
    return null;
  }

  late final RepositorioRacconti _racconti =
      widget.racconti ?? RepositorioRacconti();
  late final RepositorioParticelle _via =
      widget.via ?? RepositorioParticelle.via();
  late final RepositorioParticelle _ci =
      widget.ci ?? RepositorioParticelle.ci();
  late final RepositorioParticelle _ne =
      widget.ne ?? RepositorioParticelle.ne();

  /// La voz vive acá y no en la pantalla de cuentos: así la que se elige
  /// sigue elegida al pasar por otra sección y volver.
  late final Voz _voz = widget.voz ?? VozDelSistema();
  late final Servidor _servidor = widget.servidor ?? Servidor();

  /// El código de invitación, uno solo para toda la app: el que se escribe
  /// en el chat habilita también las palabras nuevas de los cuentos.
  late final Invitacion _invitacion = widget.invitacion ?? Invitacion();

  /// Lo que se lleva hecho. Vive acá porque lo alimentan casi todas las
  /// secciones y lo muestra el inicio.
  late final Progreso _progreso = widget.progreso ?? Progreso();

  /// El aviso de los tres días sin practicar.
  late final Avisos _avisos = widget.avisos ?? AvisosDeAndroid();

  /// El reproductor, uno solo para toda la app.
  ///
  /// Lo usan el podcast y la radio, nunca las dos a la vez. Vive acá y no
  /// adentro de cada pantalla porque el servicio de Android que hace sonar el
  /// audio con la pantalla bloqueada sirve para un solo reproductor: con dos,
  /// la notificación y los botones del auricular no saben a cuál le hablan.
  ///
  /// Las pantallas lo pausan al salir; soltarlo es trabajo de acá.
  late final Reproductor _reproductor =
      widget.reproductor ?? ReproductorDeVerdad();

  /// Dónde se está parado. Null es el inicio, con los cuatro botones.
  Seccion? _seccion;

  /// True cuando se entró a gramática pero todavía no se eligió cuál.
  bool _eligiendoTema = false;

  DatosVerbos? _datos;

  /// Solo se llena si los verbos no se pudieron cargar: ahí no hay nada que
  /// practicar y hay que decirlo. El chequeo de verbos nuevos, en cambio, es
  /// silencioso.
  String _error = '';

  /// La sección Verbos alterna entre el quiz y la pantalla de selección.
  bool _eligiendoVerbos = false;

  /// La sección Frases alterna igual: primero se elige, después se practica.
  bool _eligiendoFrases = true;
  List<String>? _verbosFrases;
  List<String>? _tiemposFrases;
  int _generacionFrases = 0;

  /// Null mientras el usuario no eligió nada: en ese caso se practica con
  /// todos los verbos, así los que llegan por actualización entran solos.
  List<String>? _verbosElegidos;
  List<String>? _tiemposElegidos;

  /// Cambia en cada "Empezar" para que el quiz arranque de cero (puntaje
  /// incluido), igual que en Kivy, que recreaba el widget.
  int _generacionQuiz = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cargarDatos();
    _cargarFrases();
    _cargarArticoli();
    _cargarPreposizioni();
    _cargarRacconti();
    _cargarVia();
    _cargarParticelle();
    _invitacion.listo();
    _cargarProgreso();
    _cargarCamino();
  }

  /// Lee el camino y redibuja cuando está. Mientras tanto el mapa se ve
  /// sin ciudades, que es menos de un parpadeo.
  Future<void> _cargarCamino() async {
    await _camino.cargar();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reproductor.soltar();
    super.dispose();
  }

  /// Cuando la app se va a segundo plano, el aviso se corre tres días
  /// para adelante.
  ///
  /// Es el único momento en que vale reprogramarlo: ahí el que estuvo
  /// practicando ya terminó y el último día está al día. Hacerlo en cada
  /// lección sería pedirle a Android que reescriba la alarma veinte veces
  /// por sesión para terminar en el mismo lugar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.paused) {
      acomodarElAviso(_avisos, _progreso);
    }
  }

  Future<void> _cargarProgreso() async {
    await _progreso.cargar();
    // Se prepara el aviso recién acá, con el progreso leído: si se
    // programara antes, el último día practicado todavía sería null y el
    // aviso caería tres días después de abrir la app en vez de tres días
    // después de la última vez que practicó.
    if (await _avisos.preparar()) {
      await acomodarElAviso(_avisos, _progreso);
    }
    // Acá se cobraban las semanas sin estudiar, apagando una luz por
    // cada una. No hay nada que cobrar: desde que la barra cuenta días
    // seguidos, no venir corta la racha y nada más, que es castigo
    // suficiente y no hace falta escribirlo en ningún lado.
    if (!mounted) return;
    setState(() {});
  }

  /// Las frases se leen al arrancar y, si hay internet, se chequea si GitHub
  /// tiene una tanda nueva. No bloquea nada: si falla, se sigue con las que
  /// ya están.
  Future<void> _cargarFrases() async {
    await _frasesLocales.cargar();
    await _frasesLocales.verificarActualizacion();
  }

  /// Igual que las frases: se leen las guardadas y se chequea GitHub por si
  /// hay palabras nuevas.
  Future<void> _cargarArticoli() async {
    await _articoli.cargar();
    await _articoli.verificarActualizacion();
  }

  /// Igual que los artículos.
  Future<void> _cargarPreposizioni() async {
    await _preposizioni.cargar();
    await _preposizioni.verificarActualizacion();
  }

  /// Igual que el resto.
  Future<void> _cargarRacconti() async {
    await _racconti.cargar();
    await _racconti.verificarActualizacion();
  }

  /// Igual que el resto.
  Future<void> _cargarVia() async {
    await _via.cargar();
    await _via.verificarActualizacion();
  }

  /// Las dos partículas, que se leen igual que el via.
  Future<void> _cargarParticelle() async {
    for (final repositorio in [_ci, _ne]) {
      await repositorio.cargar();
      await repositorio.verificarActualizacion();
    }
  }

  Future<void> _cargarDatos() async {
    try {
      final datos = await _repositorio.cargar();
      if (!mounted) return;
      setState(() => _datos = datos);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'No se pudieron cargar los verbos: $e');
      return;
    }

    // El chequeo va después de mostrar los verbos guardados, para que la app
    // sea usable aunque no haya internet. Si llegan verbos nuevos aparecen
    // solos, sin avisar nada.
    final resultado = await _repositorio.verificarActualizacion(
      _datos!.version,
    );
    if (!mounted || resultado.datos == null) return;
    setState(() => _datos = resultado.datos);
  }

  void _irA(Seccion seccion) {
    setState(() {
      _seccion = seccion;
      _eligiendoTema = false;
      // Tocar "Verbos" o "Frases" lleva a elegir qué practicar, como en la app
      // Kivy. Si se conservara el paso, al volver desde otra sección caía
      // directo en la práctica y no se podía cambiar la selección.
      if (seccion == Seccion.verbos) _eligiendoVerbos = true;
      if (seccion == Seccion.frases) _eligiendoFrases = true;
      // Al entrar a una sección se cierra la ciudad: al volver se
      // vuelve al mapa, que ahora es el inicio.
      _ciudad = null;
      _album = false;
    });
    // Entrar a practicar ya cuenta como haber practicado hoy, aunque después
    // no se acierte nada.
    _progreso.practico();
  }

  void _irAlDestino(Destino destino) {
    switch (destino) {
      case Destino.biblioteca:
        _irA(Seccion.biblioteca);
      case Destino.hablar:
        _irA(Seccion.hablar);
      case Destino.chat:
        _irA(Seccion.chat);
      case Destino.radio:
        _irA(Seccion.radio);
      case Destino.gramatica:
        setState(() {
          _seccion = null;
          _eligiendoTema = true;
        });
    }
  }

  /// Empezar un escalón del camino.
  ///
  /// La lección que manda a leer un cuento no abre una pantalla propia:
  /// lleva a la Biblioteca, que abre justo en Racconti, donde está el
  /// cuento con su voz y su traducción. Duplicar eso adentro de la lección
  /// sería tener dos lectores distintos del mismo cuento.
  void _empezarLeccion(Leccion leccion) {
    if (leccion.esLectura) {
      _irA(Seccion.biblioteca);
      return;
    }
    setState(() => _leccion = leccion);
    _progreso.practico();
  }

  void _cerrarLeccion() => setState(() => _leccion = null);

  /// Los cuentos que todavía no se abrieron, con el motivo.
  ///
  /// Un cuento está cerrado si alguna ciudad lo reclama y su prueba no se
  /// aprobó. Los que no reclama nadie se leen siempre: no tendría sentido
  /// cerrar un cuento que ninguna ciudad abre nunca.
  Map<String, String> _cuentosCerrados() => {
    for (final ciudad in _camino.camino.ciudades)
      if (ciudad.racconto.isNotEmpty && !_progreso.hizo('${ciudad.id}-prueba'))
        ciudad.racconto: 'Se abre al pasar la prueba de ${ciudad.nombre}',
  };

  /// Qué cuento le toca a cada ciudad, en el orden del viaje.
  ///
  /// La Biblioteca los pone en su propio estante y necesita las dos cosas:
  /// cuáles son del viaje y de qué ciudad es cada uno. Sale del camino y
  /// no de una lista escrita a mano, así que el día que entre una ciudad
  /// nueva con su cuento, el cuento se muda de estante solo.
  Map<String, String> _cuentosDelViaje() => {
    for (final ciudad in _camino.camino.ciudades)
      if (ciudad.racconto.isNotEmpty) ciudad.racconto: ciudad.nombre,
  };

  /// El título del cuento que abre esta prueba, si abre alguno.
  String _cuentoQueAbre(Leccion leccion) {
    if (!leccion.esPrueba) return '';
    final ciudad = _ciudadAbierta;
    if (ciudad == null || ciudad.racconto.isEmpty) return '';
    for (final obra in _racconti.datos.obras) {
      if (obra.id == ciudad.racconto) return obra.titulo;
    }
    return '';
  }

  /// Lo que ya se dio antes de [leccion].
  ///
  /// Normalmente son las lecciones anteriores de la misma ciudad. Si es
  /// la prueba que cierra un nivel, en cambio, entra todo el nivel: de
  /// eso se trata un integrador.
  List<Leccion> _loDadoAntesDe(Leccion leccion) {
    final ciudad = _ciudadAbierta;
    if (ciudad == null) return const [];
    final dadas = <Leccion>[];
    if (leccion.integradora) {
      for (final otra in _camino.camino.ciudades) {
        if (otra.id == ciudad.id) break;
        if (otra.nivel != ciudad.nivel) continue;
        dadas.addAll(otra.lecciones.where((l) => !l.esPrueba));
      }
    }
    final donde = ciudad.lecciones.indexWhere((l) => l.id == leccion.id);
    if (donde > 0) {
      dadas.addAll(
        ciudad.lecciones.sublist(0, donde).where((l) => !l.esPrueba),
      );
    }
    return dadas;
  }

  /// Un paso para atrás. Desde una sección de gramática se vuelve a la lista
  /// de temas, no al inicio: es de donde se entró.
  void _volver() {
    // Adentro de una lección o de una ciudad, atrás es salir de ahí: no
    // cerrar la app, que es lo que hacía antes de que el mapa fuera el
    // inicio.
    if (_leccion != null) {
      _cerrarLeccion();
      return;
    }
    if (_album) {
      setState(() => _album = false);
      return;
    }
    if (_seccion == null && !_eligiendoTema && _ciudad != null) {
      setState(() => _ciudad = null);
      return;
    }
    setState(() {
      if (_seccion != null && _esDeGramatica(_seccion!)) {
        _seccion = null;
        _eligiendoTema = true;
      } else {
        _seccion = null;
        _eligiendoTema = false;
      }
    });
  }

  static bool _esDeGramatica(Seccion seccion) => const {
    Seccion.frases,
    Seccion.verbos,
    Seccion.articoli,
    Seccion.preposizioni,
    Seccion.via,
    Seccion.ci,
    Seccion.ne,
  }.contains(seccion);

  /// El inicio es el mapa pelado. Con una ciudad o una lección abierta no
  /// se está en el inicio, aunque no haya sección: el botón de atrás del
  /// celular tiene que cerrar eso, no la app.
  bool get _enElInicio =>
      _seccion == null && !_eligiendoTema && _ciudad == null && !_album;

  /// Quién lleva la cabecera de la app. El mapa no, y la ciudad y la
  /// lección tampoco: cada una dibuja la suya, con su flecha o su cruz.
  bool get _llevaEncabezado => _seccion != null || _eligiendoTema;

  void _empezarFrases(List<String> verbos, List<String> tiempos) {
    setState(() {
      _verbosFrases = _recordar(verbos, _datos?.verbos.keys);
      _tiemposFrases = _recordar(tiempos, tiemposDisponibles);
      _eligiendoFrases = false;
      _generacionFrases++;
    });
  }

  void _empezarQuiz(List<String> verbos, List<String> tiempos) {
    setState(() {
      _verbosElegidos = _recordar(verbos, _datos?.verbos.keys);
      _tiemposElegidos = _recordar(tiempos, tiemposDisponibles);
      _eligiendoVerbos = false;
      _generacionQuiz++;
    });
  }

  /// Guarda la selección para volver a mostrarla tildada la próxima vez.
  ///
  /// Si el usuario tildó todo, se guarda null en vez de la lista completa:
  /// "todos" sigue significando todos, así los verbos que lleguen después por
  /// actualización entran solos en vez de aparecer destildados.
  List<String>? _recordar(List<String> elegidos, Iterable<String>? universo) {
    if (universo != null && elegidos.toSet().containsAll(universo)) return null;
    return elegidos;
  }

  /// Los verbos con los que se practica: la selección del usuario, o todos si
  /// todavía no eligió nada (así los que llegan por actualización entran solos).
  List<Verbo> _resolverVerbos(List<String>? elegidos) {
    final todos = _datos?.verbos ?? {};
    if (elegidos == null) return todos.values.toList();
    return elegidos
        .where(todos.containsKey)
        .map((nombre) => todos[nombre]!)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // El botón de atrás del celular hace lo mismo que la flecha; desde el
      // inicio sí cierra la app, que es lo que se espera.
      canPop: _enElInicio,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _volver();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                if (_llevaEncabezado) ...[
                  Encabezado(titulo: _titulo(), alVolver: _volver),
                  const SizedBox(height: 6),
                ],
                // Arriba de todo y sin ocupar nada cuando no hay novedades.
                AvisoActualizacion(actualizacion: widget.actualizacion),
                Expanded(child: _cuerpo()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _titulo() =>
      _seccion?.etiqueta ?? (_eligiendoTema ? 'Gramática' : nombreDeLaApp);

  Widget _cuerpo() {
    final seccion = _seccion;
    if (seccion == null) {
      if (_eligiendoTema) return PantallaGramatica(alElegir: _irA);

      final haciendo = _leccion;
      if (haciendo != null) {
        return PantallaLeccion(
          leccion: haciendo,
          voz: _voz,
          // Lo que ya se dio en esta ciudad: de ahí salen el repaso del
          // final y, si esto es la prueba, todas sus preguntas.
          antes: _loDadoAntesDe(haciendo),
          abre: _cuentoQueAbre(haciendo),
          alSalir: _cerrarLeccion,
          alTerminar: (errores) {
            _progreso.termino(haciendo.id, errores: errores);
            _cerrarLeccion();
          },
        );
      }

      // El álbum del viaje, que se abre tocando al perrito del mapa.
      // Lleva su propia cabecera, como la ciudad.
      if (_album) {
        return PantallaAlbum(
          ciudades: _camino.camino.ciudades,
          progreso: _progreso,
          alVolver: () => setState(() => _album = false),
        );
      }

      final abierta = _ciudadAbierta;
      if (abierta != null) {
        return PantallaCiudad(
          ciudad: abierta,
          progreso: _progreso,
          alVolver: () => setState(() => _ciudad = null),
          alIrA: _irAlDestino,
          alEmpezar: _empezarLeccion,
        );
      }

      // El mapa es la primera pantalla de la app.
      //
      // Sin cartel de "cargando" en el medio: el mapa se dibuja de una y
      // las ciudades aparecen cuando el archivo terminó de leerse, que es
      // un parpadeo. Un cartel que gira acá sería lo primero que se ve al
      // abrir la app, y además no deja nunca quieta a la pantalla.
      return PantallaMapa(
        ciudades: _camino.camino.ciudades,
        progreso: _progreso,
        alElegir: (ciudad) => setState(() => _ciudad = ciudad.id),
        alIrA: _irAlDestino,
        alVerElAlbum: () => setState(() => _album = true),
      );
    }

    switch (seccion) {
      case Seccion.biblioteca:
        return PantallaBiblioteca(
          reproductor: _reproductor,
          repositorioRacconti: _racconti,
          voz: _voz,
          bloqueados: _cuentosCerrados(),
          delViaje: _cuentosDelViaje(),
        );
      case Seccion.radio:
        return PantallaRadio(reproductor: _reproductor);
      case Seccion.articoli:
        return PantallaArticoli(repositorio: _articoli, progreso: _progreso);
      case Seccion.frases:
        return _seccionFrases();
      case Seccion.verbos:
        return _seccionVerbos();
      case Seccion.preposizioni:
        return PantallaPreposizioni(
          repositorio: _preposizioni,
          progreso: _progreso,
        );
      case Seccion.hablar:
        return PantallaPronunciacion(
          voz: _voz,
          escucha: widget.escucha,
          progreso: _progreso,
        );
      case Seccion.via:
        return PantallaVia(repositorio: _via, progreso: _progreso);
      case Seccion.ci:
        return PantallaParticella(
          repositorio: _ci,
          tituloAyuda: 'Cómo se usa el «ci»',
          ayuda: ayudaDelCi,
          etiquetaEscribir: 'Escribí en italiano, con el ci',
          progreso: _progreso,
        );
      case Seccion.ne:
        return PantallaParticella(
          repositorio: _ne,
          tituloAyuda: 'Cómo se usa el «ne»',
          ayuda: ayudaDelNe,
          etiquetaEscribir: 'Escribí en italiano, con el ne',
          progreso: _progreso,
        );
      case Seccion.chat:
        // Sin key ni nada que guarde el estado: al cambiar de sección esta
        // pantalla se destruye y la charla se olvida, que es lo que se pidió.
        return PantallaConversacion(
          servidor: _servidor,
          voz: _voz,
          invitacion: _invitacion,
        );
    }
  }

  Widget _seccionFrases() {
    final datos = _datos;
    if (datos == null) {
      return const Center(
        child: Text(
          'Cargando verbos...',
          style: TextStyle(fontSize: 16, color: Tema.textoTenue),
        ),
      );
    }

    if (_eligiendoFrases) {
      return PantallaSeleccion(
        // La clave separa esta pantalla de la de Verbos: sin ella Flutter
        // reutiliza el State entre secciones y una se lleva los tildes de la
        // otra.
        key: const ValueKey('seleccion-frases'),
        verbos: datos.verbos,
        alConfirmar: _empezarFrases,
        verbosMarcados: _verbosFrases,
        tiemposMarcados: _tiemposFrases,
      );
    }

    return PantallaFrases(
      key: ValueKey(_generacionFrases),
      verbos: _resolverVerbos(_verbosFrases),
      tiempos: _tiemposFrases ?? tiemposDisponibles,
      frasesLocales: _frasesLocales,
      progreso: _progreso,
    );
  }

  Widget _seccionVerbos() {
    final datos = _datos;
    if (datos == null) {
      return Center(
        child: Text(
          _error.isEmpty ? 'Cargando verbos...' : _error,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: Tema.textoTenue),
        ),
      );
    }

    if (_eligiendoVerbos) {
      return PantallaSeleccion(
        key: const ValueKey('seleccion-verbos'),
        verbos: datos.verbos,
        alConfirmar: _empezarQuiz,
        verbosMarcados: _verbosElegidos,
        tiemposMarcados: _tiemposElegidos,
      );
    }

    return PantallaQuiz(
      key: ValueKey(_generacionQuiz),
      verbos: _resolverVerbos(_verbosElegidos),
      tiempos: _tiemposElegidos ?? tiemposDisponibles,
      progreso: _progreso,
    );
  }
}
