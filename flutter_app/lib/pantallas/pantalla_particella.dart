import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/progreso.dart';
import '../constantes.dart';
import '../datos/repositorio_particelle.dart';
import '../logica/correccion.dart';
import '../logica/modo_respuesta.dart';
import '../logica/seleccion_azar.dart';
import '../modelos/particella.dart';
import '../tema.dart';
import '../widgets/boton_opcion.dart';
import '../widgets/campo_texto.dart';
import '../widgets/hoja_ayuda.dart';
import '../widgets/pastilla.dart';
import '../widgets/tarjeta_pregunta.dart';
import '../widgets/teclado.dart';

/// Práctica de una partícula: la misma pantalla para «ci» y para «ne».
///
/// Las dos se practican igual —una frase con un hueco y cuatro botones— y lo
/// único que cambia es de dónde salen las frases y qué dice la ayuda. Por eso
/// esto está parametrizado en vez de copiado: Via y Preposizioni son dos
/// copias casi iguales de cuatrocientas líneas, y no hacían falta dos más.
///
/// Las frases de ci y ne se mezclan a propósito: varias de las del ci se
/// contestan con ne, lo o la, porque el error que importa no es escribir mal
/// la partícula sino elegir la que no va.
class PantallaParticella extends StatefulWidget {
  const PantallaParticella({
    super.key,
    required this.repositorio,
    required this.tituloAyuda,
    required this.ayuda,
    required this.etiquetaEscribir,
    this.progreso,
  });

  final RepositorioParticelle repositorio;

  /// Lo que dice el botón de info al abrirse.
  final String tituloAyuda;
  final List<SeccionAyuda> ayuda;

  /// La consigna del modo escribir: "Escribí en italiano, con el ci".
  final String etiquetaEscribir;

  /// Para sumar los aciertos al progreso general. Null en los tests que no lo
  /// miran.
  final Progreso? progreso;

  @override
  State<PantallaParticella> createState() => _PantallaParticellaState();
}

class _PantallaParticellaState extends State<PantallaParticella> {
  late final RepositorioParticelle _repositorio = widget.repositorio;
  final _azar = Random();

  List<FraseParticella> _frases = const [];
  FraseParticella? _actual;
  ModoRespuesta _modo = ModoRespuesta.elegir;

  String _elegida = '';
  String _texto = '';
  List<PalabraCorregida> _correccion = const [];
  bool _mostrandoResultado = false;
  int _puntaje = 0;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _empezar();
  }

  Future<void> _empezar() async {
    await _repositorio.cargar();
    if (!mounted) return;
    _frases = _repositorio.datos.frases;
    _nueva();
  }

  void _nueva() {
    setState(() {
      _limpiar();
      if (_frases.isEmpty) {
        _actual = null;
        return;
      }
      // No repetir la misma frase dos veces seguidas.
      FraseParticella elegida;
      do {
        elegida = _frases[_azar.nextInt(_frases.length)];
      } while (_frases.length > 1 && elegida.frase == _actual?.frase);
      _actual = elegida;
    });
  }

  void _limpiar() {
    _elegida = '';
    _texto = '';
    _correccion = const [];
    _mostrandoResultado = false;
  }

  /// Cambiar de modo deja la misma frase pero borra lo contestado: si no, se
  /// pasaría a escribir con la respuesta ya elegida a la vista.
  void _cambiarModo(ModoRespuesta modo) {
    if (modo == _modo) return;
    setState(() {
      _modo = modo;
      _limpiar();
    });
  }

  void _tocar(String opcion) {
    if (_mostrandoResultado) return;
    setState(() => _elegida = opcion);
  }

  void _onTecla(String tecla) {
    if (_mostrandoResultado) return;
    setState(() => _texto = aplicarTecla(_texto, tecla));
  }

  bool get _hayRespuesta => switch (_modo) {
    ModoRespuesta.elegir => _elegida.isNotEmpty,
    ModoRespuesta.escribir => _texto.trim().isNotEmpty,
  };

  bool get _acerto => switch (_modo) {
    ModoRespuesta.elegir => _actual != null && _elegida == _actual!.correcta,
    ModoRespuesta.escribir => todoAcertado(_correccion),
  };

  void _accionBoton() {
    if (_mostrandoResultado) {
      _nueva();
      return;
    }
    final actual = _actual;
    if (actual == null || !_hayRespuesta) return;

    setState(() {
      if (_modo == ModoRespuesta.escribir) {
        _correccion = corregir(correcta: actual.resuelta, respuesta: _texto);
      }
      _total++;
      if (_acerto) {
        _puntaje++;
        widget.progreso?.acerto();
      }
      _mostrandoResultado = true;
    });
  }

  void _abrirAyuda() {
    mostrarAyuda(context, titulo: widget.tituloAyuda, secciones: widget.ayuda);
  }

  @override
  Widget build(BuildContext context) {
    final actual = _actual;
    if (actual == null) {
      return const Center(
        child: Text(
          'Todavía no hay frases cargadas.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: Tema.textoTenue),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                _encabezado(),
                const SizedBox(height: 12),
                if (_modo == ModoRespuesta.elegir) ...[
                  _tarjetaConHueco(actual),
                  const SizedBox(height: 16),
                  FilaOpciones(
                    opciones: actual.opciones,
                    elegido: _elegida,
                    correcta: actual.correcta,
                    mostrandoResultado: _mostrandoResultado,
                    onTocar: _tocar,
                  ),
                ] else ...[
                  TarjetaPregunta(
                    etiqueta: widget.etiquetaEscribir,
                    texto: "'${actual.espanol}'",
                    // Chica: abajo va el teclado y el botón tiene que entrar.
                    alto: 112,
                  ),
                  const SizedBox(height: 12),
                  CampoTexto(
                    texto: _texto,
                    placeholderTexto: 'Escribí la frase...',
                  ),
                ],
                const SizedBox(height: 10),
                // Alto mínimo para que el botón no salte al aparecer la
                // explicación, pero que pueda crecer si es larga.
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 92),
                  child: _resultado(actual),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
        // Afuera del scroll y pegado arriba del teclado, para que no se vaya
        // de la pantalla cuando el teclado ocupa media pantalla.
        SizedBox(
          height: 58,
          child: ElevatedButton(
            onPressed: _hayRespuesta || _mostrandoResultado
                ? _accionBoton
                : null,
            style: Tema.botonPrincipal,
            child: Text(
              _mostrandoResultado ? 'Siguiente' : 'Verificar',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_modo == ModoRespuesta.escribir)
          // El apóstrofo, igual que en Via: acá aparece en un po', l'ho y
          // c'è, que salen todo el tiempo en estas frases.
          Teclado(onTecla: _onTecla, teclasExtra: const ["'"]),
      ],
    );
  }

  /// Puntaje, los dos modos y el botón de la explicación.
  Widget _encabezado() {
    // El puntaje va en su propio renglón, como en las otras prácticas. Las
    // pastillas y la info van abajo y no al lado: los tres juntos no entran en
    // un celular angosto, y lo que se caía del borde era justo el botón de
    // cambiar de modo.
    return Column(
      children: [
        ChipPuntaje(puntaje: _puntaje, total: _total),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final modo in ModoRespuesta.values) ...[
              Pastilla(
                texto: modo.etiqueta,
                activa: _modo == modo,
                alTocar: () => _cambiarModo(modo),
              ),
              const SizedBox(width: 6),
            ],
            const Spacer(),
            SizedBox(
              width: 34,
              height: 34,
              child: IconButton(
                onPressed: _abrirAyuda,
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.info_outline),
                color: Tema.verde,
                tooltip: widget.tituloAyuda,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// La frase con el hueco, y abajo la traducción. El hueco se va llenando con
  /// lo que se toca, así se lee la frase entera antes de verificar.
  Widget _tarjetaConHueco(FraseParticella actual) {
    final (antes, despues) = actual.partes;
    final sinElegir = _elegida.isEmpty;
    final color = !_mostrandoResultado
        ? Tema.verdeOscuro
        : _acerto
        ? Tema.correcto
        : Tema.incorrecto;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Tema.superficie,
        borderRadius: BorderRadius.circular(Tema.radio),
        boxShadow: Tema.sombra,
      ),
      child: Column(
        children: [
          const Text(
            'COMPLETÁ LA FRASE',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: Tema.verde,
            ),
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              style: const TextStyle(
                fontSize: 21,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: Tema.titulo,
              ),
              children: [
                TextSpan(text: antes),
                TextSpan(
                  text: sinElegir ? hueco : _elegida,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: sinElegir ? Tema.borde : color,
                  ),
                ),
                TextSpan(text: despues),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            actual.espanol,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Tema.textoTenue),
          ),
        ],
      ),
    );
  }

  /// Si acertó o no, la frase completa y por qué va ese verbo.
  Widget _resultado(FraseParticella actual) {
    if (!_mostrandoResultado) return const SizedBox.shrink();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _acerto ? Icons.check_circle : Icons.cancel,
              color: _acerto ? Tema.correcto : Tema.incorrecto,
              size: 20,
            ),
            const SizedBox(width: 6),
            Flexible(child: _frasePintada(actual)),
          ],
        ),
        if (actual.explicacion.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            actual.explicacion,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.3,
              color: Tema.textoTenue,
            ),
          ),
        ],
      ],
    );
  }

  /// En el modo de escribir la frase correcta sale palabra por palabra, en
  /// verde lo que escribió y en rojo lo que le faltó. En el de elegir alcanza
  /// con mostrarla entera.
  Widget _frasePintada(FraseParticella actual) {
    if (_modo == ModoRespuesta.elegir) {
      return Text(
        _acerto ? '¡Correcto!' : 'Va: ${actual.resuelta}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: _acerto ? Tema.correcto : Tema.incorrecto,
        ),
      );
    }

    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        children: [
          for (var i = 0; i < _correccion.length; i++)
            TextSpan(
              text: i == 0
                  ? _correccion[i].palabra
                  : ' ${_correccion[i].palabra}',
              style: TextStyle(
                color: _correccion[i].acertada
                    ? Tema.correcto
                    : Tema.incorrecto,
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// Lo que explica el botón de info. Está acá y no en el JSON a propósito: no
/// es contenido que se agregue seguido, y así se puede escribir con ejemplos
/// que acompañan a los ejercicios.

/// Lo que explica el botón de info del «ci». Está acá y no en el JSON por lo
/// mismo que el del via: no es contenido que se agregue seguido.
const List<SeccionAyuda> ayudaDelCi = [
  SeccionAyuda(
    titulo: 'Lo que más hace: reemplazar un lugar',
    cuerpo:
        'Si el lugar ya se nombró, el italiano no lo repite: lo cambia '
        'por «ci», que va adelante del verbo. En castellano casi siempre se '
        'traduce por nada.',
    ejemplos: [
      'Vai al mercato? Sì, ci vado = ¿Vas al mercado? Sí, voy',
      'A Roma ci sono stato due volte = En Roma estuve dos veces',
      'Non ci torno più = No vuelvo más (ahí)',
    ],
  ),
  SeccionAyuda(
    titulo: 'Pegado a un verbo, donde no se traduce',
    cuerpo:
        'Hay verbos que en italiano piden «ci» siempre. No hay regla: se '
        'aprenden de a uno, como en castellano se aprende «darse cuenta».',
    ejemplos: [
      'pensarci = pensarlo · ci penso io',
      'provarci = intentarlo · ci provo',
      'crederci = creerlo · non ci credo',
      'riuscirci = lograrlo · non ci riesco',
      'metterci = tardar · ci ho messo un\'ora',
      'volerci = hacer falta, tardar · ci vuole tempo',
    ],
  ),
  SeccionAyuda(
    titulo: 'También quiere decir «a nosotros»',
    cuerpo:
        'Es el mismo «ci» pero otro trabajo. Se distingue por el sentido: '
        'si no hay ningún lugar del que se venga hablando, es «nos».',
    ejemplos: [
      'Ci ha scritto ieri = Nos escribió ayer',
      'Il cameriere ci ha portato il conto = El mesero nos trajo la cuenta',
      'Ci hanno detto di aspettare = Nos dijeron que esperáramos',
    ],
  ),
  SeccionAyuda(
    titulo: 'Y el que ya usás sin pensarlo',
    cuerpo: 'c\'è y ci sono llevan el mismo «ci». Literalmente es «ahí hay».',
    ejemplos: [
      "c'è un bar qui vicino = hay un bar acá cerca",
      'ci sono due ragazzi = hay dos chicos',
    ],
  ),
  SeccionAyuda(
    titulo: 'Cuándo NO es ci',
    cuerpo:
        'Es el error que más cuesta sacarse. Un lugar lleva «ci»; una '
        'cosa entera lleva lo, la, li, le; una cantidad o un tema con «di» '
        'llevan «ne».',
    ejemplos: [
      'Vai in centro? Ci vado — lugar',
      'Prendi il caffè? Lo prendo — la cosa',
      'Quanti ne vuoi? Ne voglio due — cantidad',
      'Parli del lavoro? Ne parlo — tema con di',
      'pensare A algo → ci penso · parlare DI algo → ne parlo',
    ],
  ),
];

/// Lo que explica el botón de info del «ne».
const List<SeccionAyuda> ayudaDelNe = [
  SeccionAyuda(
    titulo: 'Con una cantidad es obligatorio',
    cuerpo:
        'Acá no hay elección: en italiano no se puede decir «ho trenta» '
        'ni «voglio due». Si hay un número o una cantidad y la cosa ya se '
        'nombró, tiene que aparecer «ne».',
    ejemplos: [
      'Quanti anni hai? Ne ho trenta = Tengo treinta',
      'Quante pizze? Ne prendiamo tre = Llevamos tres',
      'Hai soldi? Ne ho pochi = Tengo poca',
      "Quanto zucchero? Ne voglio un po' = Quiero un poco",
    ],
  ),
  SeccionAyuda(
    titulo: 'También es «de eso»',
    cuerpo:
        'Reemplaza un tema entero que ya se nombró, el que en italiano '
        'venía con «di».',
    ejemplos: [
      'Parliamo del prezzo? Ne parliamo domani = Hablamos de eso mañana',
      'Hai bisogno di aiuto? Sì, ne ho bisogno = Sí, necesito',
      'Del quartiere non ne so niente = Del barrio no sé nada',
    ],
  ),
  SeccionAyuda(
    titulo: 'La pista es la preposición',
    cuerpo:
        'Los verbos que en italiano piden «di» van con «ne»; los que '
        'piden «a» van con «ci». Es lo que decide, no el significado.',
    ejemplos: [
      'parlare DI qualcosa → ne parlo',
      'avere bisogno DI → ne ho bisogno',
      'essere sicuro DI → ne sono sicuro',
      'pensare A qualcosa → ci penso',
      'andare A un posto → ci vado',
    ],
  ),
  SeccionAyuda(
    titulo: 'Cuándo NO es ne',
    cuerpo:
        'Si es la cosa entera, y no una parte ni una cantidad, va lo, la, '
        'li o le.',
    ejemplos: [
      'Mangi la pizza? La mangio tutta — toda',
      'Ne mangio due fette — dos porciones: una parte',
      'Conosci i ragazzi? Li conosco — a todos',
      'Ne conosco due — dos de ellos',
    ],
  ),
];
