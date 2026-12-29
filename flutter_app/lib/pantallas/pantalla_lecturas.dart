import 'package:flutter/material.dart';

import '../datos/descargas.dart';
import '../datos/preferencias.dart';
import '../datos/reproductor.dart';
import '../datos/repositorio_lecturas.dart';
import '../modelos/lectura.dart';
import '../tema.dart';
import 'pantalla_una_lectura.dart';

/// Las fábulas de La Fontaine, leídas en italiano.
///
/// Es el primer lugar de la app donde el audio **no viaja en el APK**. Hasta
/// ahora todo el sonido iba adentro: con tres episodios del podcast ya eran
/// 95 MB, y así no se puede crecer. Acá el catálogo viaja —es texto, pesa
/// nada, y deja ver la lista entera sin internet— y cada audio se baja
/// cuando se toca, una sola vez.
///
/// Por qué fábulas y no un libro: duran entre uno y tres minutos, son
/// historias que uno ya conoce, y cada una se cierra sola. Si no entendiste
/// una, perdiste dos minutos. Un capítulo de novela mal entendido es una
/// derrota; una fábula mal entendida es un intento más.
class PantallaLecturas extends StatefulWidget {
  const PantallaLecturas({
    super.key,
    this.repositorio,
    this.descargas,
    this.reproductor,
    this.preferencias,
  });

  final RepositorioLecturas? repositorio;
  final Descargas? descargas;
  final Reproductor? reproductor;
  final Preferencias? preferencias;

  @override
  State<PantallaLecturas> createState() => _PantallaLecturasState();
}

class _PantallaLecturasState extends State<PantallaLecturas> {
  late final RepositorioLecturas _repositorio =
      widget.repositorio ?? RepositorioLecturas();
  late final Descargas _descargas = widget.descargas ?? DescargasEnElCelular();
  late final Reproductor _reproductor =
      widget.reproductor ?? ReproductorDeVerdad();
  late final Preferencias _preferencias =
      widget.preferencias ?? Preferencias();

  /// Si se muestra el castellano debajo de cada renglón.
  ///
  /// Vive acá y no adentro del capítulo porque es de la app entera: se sale
  /// de un capítulo, se entra a otro y tiene que seguir como estaba.
  bool _conTraduccion = Preferencias.traduccionPorOmision;

  /// Cuál está abierta, con su texto. Null cuando se ve la lista.
  Lectura? _abierta;

  /// Dónde quedó guardado el audio de la que está abierta.
  String _rutaAbierta = '';

  Lecturas _catalogo = const Lecturas();
  bool _cargando = true;

  /// Cuáles ya están en el celular.
  Set<String> _guardadas = {};

  /// Cuáles se están bajando ahora.
  final Set<String> _bajando = {};

  /// Cuál falló al bajar. Se muestra en su propio renglón y se borra al
  /// reintentar: un error que se queda para siempre es ruido.
  final Set<String> _fallaron = {};

  @override
  void initState() {
    super.initState();
    _arrancar();
    _mirarLaTraduccion();
  }

  @override
  void dispose() {
    // Pausar y no soltar: el reproductor es uno solo para toda la app.
    _reproductor.pausar();
    super.dispose();
  }

  Future<void> _arrancar() async {
    final catalogo = await _repositorio.cargar();
    final guardadas =
        await _descargas.cualesEstan(catalogo.lecturas.map((f) => f.archivo));
    if (!mounted) return;
    setState(() {
      _catalogo = catalogo;
      _guardadas = guardadas;
      _cargando = false;
    });
  }

  /// La preferencia se lee aparte del catálogo y no en la misma cadena de
  /// awaits a propósito: si el archivo de preferencias tardara o no
  /// contestara, la lista no tiene por qué quedarse cargando por eso. Como
  /// el valor de arranque ya es el de siempre, lo único que hace esto es
  /// corregirlo cuando el guardado dice otra cosa.
  Future<void> _mirarLaTraduccion() async {
    final conTraduccion = await _preferencias.mostrarTraduccion();
    if (!mounted || conTraduccion == _conTraduccion) return;
    setState(() => _conTraduccion = conTraduccion);
  }

  void _cambiarTraduccion(bool mostrar) {
    setState(() => _conTraduccion = mostrar);
    // Se guarda sin esperar: la pantalla ya cambió y si el guardado falla,
    // la elección vale igual para esta sesión.
    _preferencias.usarTraduccion(mostrar);
  }

  /// Un toque abre la lectura. Con el audio ya bajado arranca sonando, como
  /// siempre; sin bajar se abre el texto y el audio espera.
  ///
  /// Antes el toque bajaba primero y abría después, así que sin señal —o sin
  /// ganas de gastar datos— no se podía ni leer. Y el texto no se baja: viaja
  /// adentro del APK. Las novelas de Matías son el caso que lo volvió
  /// evidente, que se leen enteras sin tocar internet.
  Future<void> _tocar(Lectura lectura) async {
    final donde = _guardadas.contains(lectura.archivo)
        ? await _descargas.donde(lectura.archivo)
        : null;
    if (!mounted) return;

    setState(() {
      _abierta = lectura;
      _rutaAbierta = donde?.path ?? '';
    });
  }

  /// Baja el audio del capítulo abierto y dice dónde quedó. Lo llama el
  /// botón «Escuchar» cuando el mp3 todavía no está.
  Future<String?> _bajarParaEscuchar(Lectura lectura) async {
    await _bajarla(lectura);
    if (!mounted || !_guardadas.contains(lectura.archivo)) return null;
    final donde = await _descargas.donde(lectura.archivo);
    return donde?.path;
  }

  /// Vuelve a la lista. Si el audio no se pudo abrir, lo borra: así el
  /// próximo toque lo baja de nuevo en vez de fallar siempre igual.
  Future<void> _cerrarLaFavola(Lectura lectura) async {
    // Sólo se juzga el audio si de verdad se intentó abrir: el que entró a
    // leer y se fue sin tocar Escuchar no dejó ningún audio roto.
    final anduvo = _rutaAbierta.isEmpty || _reproductor.porQueFallo == null;
    if (!anduvo) {
      await _descargas.borrar(lectura.archivo);
      if (!mounted) return;
      setState(() {
        _guardadas.remove(lectura.archivo);
        _fallaron.add(lectura.id);
      });
    }
    if (!mounted) return;
    setState(() => _abierta = null);
  }

  Future<void> _bajarla(Lectura lectura) async {
    setState(() {
      _bajando.add(lectura.id);
      _fallaron.remove(lectura.id);
    });

    final quedo =
        await _descargas.bajar(_catalogo.donde(lectura), lectura.archivo);
    if (!mounted) return;

    setState(() {
      _bajando.remove(lectura.id);
      if (quedo == null) {
        _fallaron.add(lectura.id);
      } else {
        _guardadas.add(lectura.archivo);
      }
    });
  }

  /// Baja las que falten, una por una.
  ///
  /// Una por una y no todas juntas a propósito: veintidós pedidos al mismo
  /// tiempo con señal mala fallan todos, y además así se ve avanzar la lista.
  Future<void> _bajarLasQueFaltan() async {
    for (final lectura in _catalogo.lecturas) {
      if (!mounted) return;
      if (_guardadas.contains(lectura.archivo)) continue;
      await _bajarla(lectura);
    }
  }

  List<Lectura> get _faltan => [
        for (final f in _catalogo.lecturas)
          if (!_guardadas.contains(f.archivo)) f,
      ];

  @override
  Widget build(BuildContext context) {
    final abierta = _abierta;
    if (abierta != null) {
      return PantallaUnaLectura(
        // La clave hace que cambiar de fábula arranque de cero en vez de
        // quedarse con el estado de la anterior.
        key: ValueKey(abierta.id),
        lectura: abierta,
        ruta: _rutaAbierta,
        reproductor: _reproductor,
        deQuien: _catalogo.deQuien,
        mostrarTraduccion: _conTraduccion,
        alCambiarTraduccion: _cambiarTraduccion,
        alBajarElAudio: () => _bajarParaEscuchar(abierta),
        alVolver: () => _cerrarLaFavola(abierta),
      );
    }

    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_catalogo.hay) {
      return const _Cartel('Todavía no hay fábulas cargadas.');
    }

    final faltan = _faltan;
    final bajandoTodas = _bajando.isNotEmpty && faltan.length > 1;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: [
        _DeQueVa(
          cuantas: _catalogo.lecturas.length,
          faltan: faltan,
          bajando: bajandoTodas,
          alBajarTodas: bajandoTodas ? null : _bajarLasQueFaltan,
        ),
        const SizedBox(height: 10),
        for (final lectura in _catalogo.lecturas)
          _UnaFavola(
            lectura: lectura,
            guardada: _guardadas.contains(lectura.archivo),
            bajando: _bajando.contains(lectura.id),
            fallo: _fallaron.contains(lectura.id),
            alTocar: () => _tocar(lectura),
          ),
        const SizedBox(height: 18),
        _Credito(catalogo: _catalogo),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _Cartel extends StatelessWidget {
  const _Cartel(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          texto,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Tema.textoTenue),
        ),
      ),
    );
  }
}

/// El botón de bajarlas todas, y nada más.
///
/// Antes acá había también un párrafo explicando de qué iban las fábulas y
/// cómo funcionaba la descarga. Se sacó: ocupaba media pantalla, se lee una
/// vez y después estorba todos los días. Lo que hacía falta explicar ya lo
/// dice la lista sola —cada una muestra su duración y, si no está bajada, su
/// peso—.
class _DeQueVa extends StatelessWidget {
  const _DeQueVa({
    required this.cuantas,
    required this.faltan,
    required this.bajando,
    required this.alBajarTodas,
  });

  final int cuantas;
  final List<Lectura> faltan;
  final bool bajando;
  final VoidCallback? alBajarTodas;

  /// Hasta cuánto se ofrece bajar de un saque.
  ///
  /// Las veintidós fábulas son 18 MB y ofrecerlas juntas es una comodidad.
  /// Los treinta y seis capítulos de Pinocchio son 131, y un botón que con
  /// un toque se lleva 131 MB de datos no es una comodidad: es una trampa,
  /// sobre todo para el que lo toca en la calle creyendo que es como el
  /// otro. Arriba de esto no se ofrece y cada capítulo se baja al tocarlo,
  /// que es lo que uno hace igual cuando va a escuchar uno.
  static const _cuantoEsDemasiado = 60 * 1024 * 1024;

  @override
  Widget build(BuildContext context) {
    if (faltan.isEmpty) return const SizedBox.shrink();

    final pesan = faltan.fold<int>(0, (suma, f) => suma + f.bytes);
    if (pesan > _cuantoEsDemasiado) return const SizedBox.shrink();
    final enMegas = (pesan / 1048576).toStringAsFixed(1);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: alBajarTodas,
          icon: Icon(bajando ? Icons.downloading : Icons.download),
          label: Text(
            bajando
                ? 'Bajando…'
                : faltan.length == cuantas
                    ? 'Bajar todas ($enMegas MB)'
                    : 'Bajar las que faltan ($enMegas MB)',
          ),
        ),
      ),
    );
  }
}

class _UnaFavola extends StatelessWidget {
  const _UnaFavola({
    required this.lectura,
    required this.guardada,
    required this.bajando,
    required this.fallo,
    required this.alTocar,
  });

  final Lectura lectura;
  final bool guardada;
  final bool bajando;
  final bool fallo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: SizedBox(
        width: 34,
        height: 34,
        child: Center(child: _elIcono()),
      ),
      title: Text(
        lectura.titulo,
        // Hasta dos renglones. Los títulos de los capítulos de Pinocchio
        // son el resumen entero —"La storia di Pinocchio col
        // Grillo-parlante, dove si vede come i ragazzi cattivi hanno a
        // noia di sentirsi correggere da chi ne sa più di loro"— y sin
        // tope ocupan cinco renglones cada uno: entran cinco capítulos en
        // la pantalla y son treinta y seis. Recortado se ve de qué va y
        // la lista se puede recorrer.
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w500,
          color: Tema.titulo,
        ),
      ),
      subtitle: Text(
        fallo
            ? 'No se pudo bajar. Tocá para probar de nuevo.'
            : guardada
                ? lectura.cuantoDura
                : '${lectura.cuantoDura} · ${lectura.cuantoPesa}',
        style: TextStyle(
          fontSize: 12.5,
          color: fallo ? Tema.incorrecto : Tema.textoTenue,
        ),
      ),
      onTap: bajando ? null : alTocar,
    );
  }

  Widget _elIcono() {
    if (bajando) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      );
    }
    if (fallo) {
      return const Icon(Icons.refresh, color: Tema.incorrecto);
    }
    if (!guardada) {
      // Una flecha para abajo: lo que va a pasar al tocar es que se baje.
      return const Icon(Icons.arrow_circle_down_outlined,
          color: Tema.textoTenue);
    }
    return const Icon(Icons.play_circle_fill, color: Tema.verde, size: 30);
  }
}

/// Quién las grabó. No es decorativo: son voluntarios que leyeron esto
/// gratis para que cualquiera lo pueda usar.
class _Credito extends StatelessWidget {
  const _Credito({required this.catalogo});

  final Lecturas catalogo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text(
            catalogo.credito,
            style: const TextStyle(fontSize: 12, color: Tema.textoTenue),
          ),
          if (catalogo.textoDe.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              // El texto sale de otro lado que el audio, y es justo decirlo:
              // son dos grupos de gente distintos que lo pusieron gratis.
              'El texto: ${catalogo.textoDe}.',
              style: const TextStyle(fontSize: 12, color: Tema.textoTenue),
            ),
          ],
        ],
      ),
    );
  }
}
