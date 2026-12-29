import 'dart:async';

import 'package:flutter/material.dart';

import '../datos/reproductor.dart';
import '../datos/repositorio_lecturas.dart';
import '../datos/repositorio_audio_racconti.dart';
import '../datos/repositorio_podcast.dart';
import '../datos/repositorio_racconti.dart';
import '../datos/voz.dart';
import '../modelos/lectura.dart';
import '../modelos/novela.dart';
import '../modelos/racconto.dart';
import '../tema.dart';
import '../widgets/tarjeta_biblioteca.dart';
import 'pantalla_lecturas.dart';
import 'pantalla_podcast.dart';
import 'pantalla_racconti.dart';

/// Las tapas de las dos colecciones que no son novelas.
///
/// Son constantes y no literales sueltos porque hay un test que recorre
/// assets/racconti/ buscando fotos que no use nadie: un archivo que sobra
/// pesa en el APK para nada. Para que ese test las cuente como usadas
/// tiene que poder nombrarlas.
const String tapaDeLasFavole = 'favole-tapa';
const String tapaDelPodcast = 'podcast-tapa';

/// Todo lo que hay para leer y escuchar, en un solo lugar.
///
/// Eran dos puertas en el mapa —Racconti y Escuchar— hasta que Matías las
/// marcó en rojo y pidió unirlas. La división era "tiene audio grabado o
/// no", que es una distinción del que lo armó y no del que lo usa, y
/// encima no se sostenía: las dos novelas estaban de los dos lados.
///
/// Ahora hay un estante por tipo de cosa, que es como lo dibujó él:
///
/// **Racconti**: los cuentos cortos sueltos. Trece frases, una escena, se
/// terminan de un saque. No tienen voz grabada —los lee el motor del
/// celular— y son los únicos que no hay que bajar.
///
/// **Il viaggio**: los otros cuentos cortos, los que cuelgan de una ciudad
/// del mapa y se abren al pasar su prueba. Van aparte porque no se eligen
/// igual: uno lee «La colazione» cuando quiere, y el de Palermo cuando
/// llega a Palermo. En un estante solo, los cerrados parecían cuentos
/// rotos; en el suyo son el viaje que falta.
///
/// **Novelas**: Tuky, Ferrante y Pinocchio. Historias largas partidas en
/// capítulos, con audio y con el castellano debajo de cada renglón.
///
/// **Favole**: las de La Fontaine, leídas por voluntarios de LibriVox.
/// Verso del siglo XIX, con la palabra cortada para que entre en el metro:
/// suenan más difíciles que Pinocchio aunque duren un minuto.
///
/// **Podcast**: episodios escritos y grabados para la app.
///
/// Se entra viendo los cuatro, cada uno en una fila que se corre de
/// costado, y el «Ver todos» de cada estante lo abre entero.
enum EnLaBiblioteca {
  todo('Todo'),
  racconti('Racconti'),
  viaggio('Il viaggio'),
  novelas('Novelas'),
  favole('Favole'),
  podcast('Podcast');

  const EnLaBiblioteca(this.nombre);

  /// Cómo se llama el estante: el título de su fila y, cuando se entra, el
  /// de la cabecera.
  final String nombre;
}

class PantallaBiblioteca extends StatefulWidget {
  const PantallaBiblioteca({
    super.key,
    this.reproductor,
    this.voz,
    this.repositorioRacconti,
    this.repositorioPodcast,
    this.repositorioFavole,
    this.audios,
    this.bloqueados = const {},
    this.delViaje = const {},
    this.empezarEn = EnLaBiblioteca.todo,
  });

  final Reproductor? reproductor;

  /// Lo que necesitan los racconti, que no tienen audio grabado: los lee el
  /// motor de voz del celular.
  final Voz? voz;
  final RepositorioRacconti? repositorioRacconti;

  /// Los otros dos catálogos los lee la portada para armar sus filas, así
  /// que se cargan acá y se pasan hechos.
  final RepositorioPodcast? repositorioPodcast;
  final RepositorioLecturas? repositorioFavole;

  /// Los cuentos cortos que tienen voz grabada. Inyectable para los tests.
  final RepositorioAudioRacconti? audios;

  /// Los cuentos todavía cerrados, del id al motivo. Viene de afuera porque
  /// quien sabe qué prueba se aprobó es el camino.
  final Map<String, String> bloqueados;

  /// Qué cuento le toca a cada ciudad, en el orden del viaje. Del id del
  /// cuento al nombre de la ciudad. Lo que no está acá es un cuento
  /// suelto.
  final Map<String, String> delViaje;

  final EnLaBiblioteca empezarEn;

  @override
  State<PantallaBiblioteca> createState() => _PantallaBibliotecaState();
}

class _PantallaBibliotecaState extends State<PantallaBiblioteca> {
  late EnLaBiblioteca _cual = widget.empezarEn;

  /// La novela abierta, cuando se entró a una desde el estante. Null
  /// mientras se ven las tapas.
  Novela? _novela;

  late final RepositorioRacconti _racconti =
      widget.repositorioRacconti ?? RepositorioRacconti();
  late final RepositorioPodcast _podcast =
      widget.repositorioPodcast ?? RepositorioPodcast();
  late final RepositorioLecturas _favole = widget.repositorioFavole ??
      RepositorioLecturas(archivo: 'assets/favole.json', clave: 'favole');

  List<Obra> _cuentos = const [];
  List<Lectura> _fabulas = const [];
  int _episodios = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  /// Los tres catálogos que la portada necesita para armar sus filas.
  ///
  /// Pinocchio no está: pesa casi un mega y de él sólo hacía falta un
  /// número, así que ese número vive en Novela y un test lo verifica.
  ///
  /// Cada uno se carga por su cuenta y su estante aparece cuando llega.
  /// Esperarlos a los tres para dibujar algo convertía la pantalla en un
  /// cartel de «Cargando» que tardaba lo que tardara el más lento, y el
  /// estante de novelas no necesita ningún archivo: está listo siempre.
  Future<void> _cargar() async {
    unawaited(_racconti.cargar().then((_) {
      if (!mounted) return;
      setState(() => _cuentos = [
            for (final obra in _racconti.datos.obras)
              if (!obra.tieneCapitulos) obra,
          ]);
    }));
    unawaited(_favole.cargar().then((catalogo) {
      if (!mounted) return;
      setState(() => _fabulas = catalogo.lecturas);
    }));
    unawaited(_podcast.cargar().then((podcast) {
      if (!mounted) return;
      setState(() => _episodios = podcast.episodios.length);
    }));
  }

  /// Los sueltos: los que no cuelgan de ninguna ciudad.
  List<Obra> get _comunes =>
      [for (final o in _cuentos) if (!widget.delViaje.containsKey(o.id)) o];

  /// Los del viaje, en el orden de las ciudades y no por nivel: el viaje
  /// tiene un orden, y es el del mapa.
  List<Obra> get _losDelViaje {
    final porId = {for (final o in _cuentos) o.id: o};
    return [
      for (final id in widget.delViaje.keys)
        if (porId.containsKey(id)) porId[id]!,
    ];
  }

  void _irA(EnLaBiblioteca cual) => setState(() {
        _cual = cual;
        _novela = null;
      });

  @override
  Widget build(BuildContext context) {
    // Sin fila de pastillas arriba: la sacó Matías —«esa barra ya no la
    // necesitamos»— y tenía razón. Decían lo mismo que los títulos de los
    // estantes, que están tres centímetros más abajo y con su «Ver todos»
    // al lado. Dos formas de entrar al mismo lugar, una encima de la otra,
    // comiéndose el primer renglón de la pantalla.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_cual != EnLaBiblioteca.todo)
          _CabeceraDelEstante(
            titulo: _cual.nombre,
            alVolver: () => _irA(EnLaBiblioteca.todo),
          ),
        Expanded(child: _adentro()),
      ],
    );
  }

  Widget _adentro() {
    // Una novela abierta manda sobre la pastilla: se entró a sus capítulos
    // y de ahí se sale con la flecha, no cambiando de estante.
    final novela = _novela;
    if (novela != null) {
      return _LosCapitulos(
        novela: novela,
        reproductor: widget.reproductor,
        alVolver: () => setState(() => _novela = null),
      );
    }

    return switch (_cual) {
      EnLaBiblioteca.todo => _Portada(
          comunes: _comunes,
          delViaje: _losDelViaje,
          ciudades: widget.delViaje,
          bloqueados: widget.bloqueados,
          fabulas: _fabulas,
          episodios: _episodios,
          alVerTodo: _irA,
          alAbrirCuento: _irA,
          alAbrirNovela: (cual) => setState(() => _novela = cual),
        ),
      EnLaBiblioteca.racconti => PantallaRacconti(
          key: const ValueKey('racconti'),
          repositorio: _racconti,
          voz: widget.voz,
          reproductor: widget.reproductor,
          audios: widget.audios,
          bloqueados: widget.bloqueados,
          soloEstos: {for (final o in _comunes) o.id},
        ),
      EnLaBiblioteca.viaggio => PantallaRacconti(
          key: const ValueKey('viaggio'),
          repositorio: _racconti,
          voz: widget.voz,
          reproductor: widget.reproductor,
          audios: widget.audios,
          bloqueados: widget.bloqueados,
          soloEstos: {for (final o in _losDelViaje) o.id},
          esteOrden: [for (final o in _losDelViaje) o.id],
        ),
      EnLaBiblioteca.novelas => _ElEstanteDeNovelas(
          alAbrir: (cual) => setState(() => _novela = cual),
        ),
      EnLaBiblioteca.favole => PantallaLecturas(
          key: const ValueKey('favole'),
          repositorio: _favole,
          reproductor: widget.reproductor,
        ),
      EnLaBiblioteca.podcast => PantallaPodcast(
          key: const ValueKey('podcast'),
          reproductor: widget.reproductor,
        ),
    };
  }
}

/// La cabecera de un estante abierto: de dónde salir y dónde se está.
class _CabeceraDelEstante extends StatelessWidget {
  const _CabeceraDelEstante({required this.titulo, required this.alVolver});

  final String titulo;
  final VoidCallback alVolver;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 16, 2),
      child: Row(
        children: [
          IconButton(
            onPressed: alVolver,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Volver a la biblioteca',
          ),
          Expanded(
            child: Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Tema.titulo,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Los capítulos de una novela, que son una lectura como cualquier otra.
class _LosCapitulos extends StatelessWidget {
  const _LosCapitulos({
    required this.novela,
    required this.reproductor,
    required this.alVolver,
  });

  final Novela novela;
  final Reproductor? reproductor;
  final VoidCallback alVolver;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: alVolver,
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Volver a las novelas',
              ),
              Expanded(
                child: Text(
                  novela.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Tema.titulo,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PantallaLecturas(
            key: ValueKey(novela.name),
            repositorio: RepositorioLecturas(
              archivo: novela.archivo,
              clave: novela.clave,
            ),
            reproductor: reproductor,
          ),
        ),
      ],
    );
  }
}

/// Las tres tapas de las novelas, una abajo de la otra.
class _ElEstanteDeNovelas extends StatelessWidget {
  const _ElEstanteDeNovelas({required this.alAbrir});

  final void Function(Novela) alAbrir;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 20),
      children: [
        for (final novela in Novela.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: TarjetaBiblioteca(
              titulo: novela.titulo,
              detalle: '${novela.enEspanol} · ${novela.capitulos} capítulos',
              foto: novela.tapa,
              dibujo: novela.dibujo,
              seEscucha: true,
              ancho: double.infinity,
              alto: 170,
              alTocar: () => alAbrir(novela),
            ),
          ),
      ],
    );
  }
}

/// «Todo»: un estante por fila, cada uno corriéndose de costado.
class _Portada extends StatelessWidget {
  const _Portada({
    required this.comunes,
    required this.delViaje,
    required this.ciudades,
    required this.bloqueados,
    required this.fabulas,
    required this.episodios,
    required this.alVerTodo,
    required this.alAbrirCuento,
    required this.alAbrirNovela,
  });

  /// Los cuentos sueltos y los del viaje, ya separados.
  final List<Obra> comunes;
  final List<Obra> delViaje;

  /// Del id del cuento al nombre de su ciudad.
  final Map<String, String> ciudades;

  /// Del id de la obra al motivo por el que todavía no se abre.
  final Map<String, String> bloqueados;

  final List<Lectura> fabulas;
  final int episodios;
  final void Function(EnLaBiblioteca) alVerTodo;
  final void Function(EnLaBiblioteca) alAbrirCuento;
  final void Function(Novela) alAbrirNovela;

  /// Cuántas tarjetas se ven antes de «Ver todos». Las demás están a un
  /// toque: la fila es una vidriera, no la lista.
  static const int _enLaVidriera = 8;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 16, 10),
          child: Text(
            'Aprendé italiano leyendo y escuchando.',
            style: TextStyle(fontSize: 14, color: Tema.textoTenue),
          ),
        ),
        _Estante(
          titulo: 'Racconti',
          verTodos: 'Ver todos',
          alVerTodos: () => alVerTodo(EnLaBiblioteca.racconti),
          tarjetas: [
            for (final obra in comunes.take(_enLaVidriera))
              TarjetaBiblioteca(
                titulo: obra.titulo,
                detalle: 'Nivel ${obra.nivel} · ${obra.cuantasLineas} frasi',
                foto: obra.fotoTapa,
                dibujo: obra.imagen,
                alTocar: () => alAbrirCuento(EnLaBiblioteca.racconti),
              ),
          ],
        ),
        // Los del viaje van después de los sueltos a propósito: al empezar
        // hay seis de siete cerrados, y abrir la Biblioteca para encontrar
        // una fila de candados desanima. Los sueltos se leen desde el
        // primer día.
        _Estante(
          titulo: 'Il viaggio',
          verTodos: 'Ver todos',
          alVerTodos: () => alVerTodo(EnLaBiblioteca.viaggio),
          tarjetas: [
            for (final obra in delViaje)
              TarjetaBiblioteca(
                titulo: obra.titulo,
                // La ciudad y no el nivel: en este estante lo que ubica es
                // dónde pasa, y el orden ya dice la dificultad.
                detalle: bloqueados[obra.id] ??
                    '${ciudades[obra.id]} · ${obra.cuantasLineas} frasi',
                foto: obra.fotoTapa,
                dibujo: obra.imagen,
                cerrado: bloqueados.containsKey(obra.id),
                alTocar: () => alAbrirCuento(EnLaBiblioteca.viaggio),
              ),
          ],
        ),
        _Estante(
          titulo: 'Novelas',
          verTodos: 'Ver todas',
          alVerTodos: () => alVerTodo(EnLaBiblioteca.novelas),
          tarjetas: [
            for (final novela in Novela.values)
              TarjetaBiblioteca(
                titulo: novela.titulo,
                detalle: '${novela.capitulos} capítulos',
                foto: novela.tapa,
                dibujo: novela.dibujo,
                seEscucha: true,
                alTocar: () => alAbrirNovela(novela),
              ),
          ],
        ),
        // Una tarjeta para las veintidós y no una por fábula. Hay una sola
        // tapa —veintidós dibujos para veintidós poemas de un minuto serían
        // seis megas adentro del APK—, y repetir la misma ocho veces en una
        // fila se ve peor que no tenerla. La lista entera está a un toque.
        if (fabulas.isNotEmpty)
          _Estante(
            titulo: 'Favole',
            verTodos: 'Ver todas',
            alVerTodos: () => alVerTodo(EnLaBiblioteca.favole),
            tarjetas: [
              TarjetaBiblioteca(
                titulo: 'Favole di La Fontaine',
                detalle: '${fabulas.length} fábulas en verso',
                foto: tapaDeLasFavole,
                seEscucha: true,
                ancho: 260,
                alTocar: () => alVerTodo(EnLaBiblioteca.favole),
              ),
            ],
          ),
        if (episodios > 0)
          _Estante(
            titulo: 'Podcast',
            verTodos: 'Ver todos',
            alVerTodos: () => alVerTodo(EnLaBiblioteca.podcast),
            tarjetas: [
              TarjetaBiblioteca(
                titulo: 'Episodios de DueParole',
                detalle: '$episodios episodios',
                foto: tapaDelPodcast,
                seEscucha: true,
                ancho: 260,
                alTocar: () => alVerTodo(EnLaBiblioteca.podcast),
              ),
            ],
          ),
      ],
    );
  }
}

/// Un estante: el título, «Ver todos» y la fila de tapas.
class _Estante extends StatelessWidget {
  const _Estante({
    required this.titulo,
    required this.verTodos,
    required this.alVerTodos,
    required this.tarjetas,
  });

  final String titulo;
  final String verTodos;
  final VoidCallback alVerTodos;
  final List<Widget> tarjetas;

  @override
  Widget build(BuildContext context) {
    if (tarjetas.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Tema.titulo,
                  ),
                ),
              ),
              TextButton(
                onPressed: alVerTodos,
                style: TextButton.styleFrom(
                  foregroundColor: Tema.verdeOscuro,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  verTodos,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final tarjeta in tarjetas) ...[
                tarjeta,
                if (tarjeta != tarjetas.last) const SizedBox(width: 12),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}
