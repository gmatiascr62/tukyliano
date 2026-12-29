// Los estantes de la Biblioteca.
//
// Lo que se prueba acá no es el contenido de cada uno —eso lo prueban sus
// propios tests— sino que la pastilla lleve a donde dice, que «Todo» los
// muestre a todos, y que cambiar de uno a otro arme la pantalla de nuevo
// en vez de quedarse con el estado del anterior.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tukyliano/datos/repositorio_podcast.dart';
import 'package:tukyliano/datos/repositorio_racconti.dart';
import 'package:tukyliano/datos/repositorio_lecturas.dart';
import 'package:tukyliano/modelos/lectura.dart';
import 'package:tukyliano/modelos/novela.dart';
import 'package:tukyliano/pantallas/pantalla_biblioteca.dart';
import 'package:tukyliano/pantallas/pantalla_lecturas.dart';
import 'package:tukyliano/tema.dart';

import 'descargas_falsas.dart';
import 'reproductor_falso.dart';
import 'util_pantalla.dart';
import 'voz_falsa.dart';

Future<void> _abrir(WidgetTester tester, {EnLaBiblioteca? empezarEn}) async {
  usarPantallaDeCelular(tester);
  await tester.pumpWidget(MaterialApp(
    theme: Tema.datos,
    home: Scaffold(
      body: PantallaBiblioteca(
        reproductor: ReproductorFalso(),
        voz: VozFalsa(),
        // Los catálogos se leen del disco y no del bundle: con rootBundle,
        // en un archivo que además tiene tests de widget, la espera no se
        // resuelve nunca y la portada se queda en «Cargando».
        repositorioRacconti: RepositorioRacconti(
          leerAsset: (cual) async => File(cual).readAsStringSync(),
          cliente: MockClient((_) async => http.Response('', 404)),
          carpeta: () async => null,
        ),
        repositorioPodcast: RepositorioPodcast(
          leerAsset: (cual) async => File(cual).readAsStringSync(),
        ),
        repositorioFavole: RepositorioLecturas(
          leerAsset: (cual) async => File(cual).readAsStringSync(),
          archivo: 'assets/favole.json',
          clave: 'favole',
        ),
        // Dos de los cuentos de verdad, con su ciudad: sin esto el estante
        // del viaje queda vacío y no se dibuja.
        delViaje: const {
          'un-giorno-a-olbia': 'Olbia',
          'un-sabato-a-cagliari': 'Cagliari',
        },
        empezarEn: empezarEn ?? EnLaBiblioteca.podcast,
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('se entra viendo los estantes, con su «Ver todos»',
      (tester) async {
    // Sin fila de pastillas arriba: Matías la sacó porque decía lo mismo
    // que los títulos de los estantes, tres centímetros más abajo.
    await _abrir(tester, empezarEn: EnLaBiblioteca.todo);
    await tester.pumpAndSettle();

    for (final cual in EnLaBiblioteca.values.where(
      (c) => c != EnLaBiblioteca.todo,
    )) {
      // Hacia abajo: los cinco estantes no entran en una pantalla, y lo
      // que no está dibujado no lo encuentra ningún finder.
      final estante = find.text(cual.nombre);
      await tester.scrollUntilVisible(
        estante,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(estante, findsWidgets, reason: cual.nombre);
    }
    expect(find.textContaining('Ver tod'), findsWidgets);
  });

  testWidgets('«Ver todos» abre el estante y la flecha vuelve',
      (tester) async {
    await _abrir(tester, empezarEn: EnLaBiblioteca.todo);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ver todas').first);
    await tester.pumpAndSettle();

    // El estante de novelas, con su cabecera para salir.
    expect(find.text(Novela.tuky.titulo), findsWidgets);
    expect(find.byTooltip('Volver a la biblioteca'), findsOneWidget);

    await tester.tap(find.byTooltip('Volver a la biblioteca'));
    await tester.pumpAndSettle();

    expect(find.text('Racconti'), findsWidgets);
  });

  test('cada novela sabe de qué catálogo sale', () {
    // Es lo único que las distingue: la misma pantalla con otro archivo.
    // Si estos se cruzan, Pinocchio muestra Tuky y nadie se entera hasta
    // abrirlo.
    expect(Novela.tuky.archivo, 'assets/tuky.json');
    expect(Novela.ferrante.archivo, 'assets/ferrante.json');
    expect(Novela.pinocchio.archivo, 'assets/pinocchio.json');
    for (final novela in Novela.values) {
      expect(novela.clave, 'capitulos', reason: novela.name);
    }
  });

  testWidgets('se puede entrar derecho a las fábulas', (tester) async {
    await _abrir(tester, empezarEn: EnLaBiblioteca.favole);
    await tester.pump();

    expect(find.byKey(const ValueKey('favole')), findsOneWidget);
  });

  testWidgets('cambiar de estante arma la pantalla de nuevo', (tester) async {
    // Con la misma key, Flutter reusaría el estado y el podcast arrancaría
    // mostrando lo que quedó de las fábulas.
    await _abrir(tester, empezarEn: EnLaBiblioteca.favole);
    await tester.pump();
    expect(find.byKey(const ValueKey('favole')), findsOneWidget);

    await tester.tap(find.byTooltip('Volver a la biblioteca'));
    await tester.pumpAndSettle();
    // El estante del podcast está al final. Primero se baja hasta su
    // título —antes de eso no está dibujado y no hay de quién buscar el
    // «Ver todos»— y recién después se lo pide.
    await tester.scrollUntilVisible(
      find.text('Podcast'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final verElPodcast = find.descendant(
      of: find
          .ancestor(of: find.text('Podcast'), matching: find.byType(Column))
          .first,
      matching: find.text('Ver todos'),
    );
    await tester.tap(verElPodcast);
    // pump y no pumpAndSettle: la pantalla del podcast arranca con su
    // ruedita y con el reloj falso esa espera no termina nunca.
    await tester.pump();

    expect(find.byKey(const ValueKey('podcast')), findsOneWidget);
    expect(find.byKey(const ValueKey('favole')), findsNothing);
  });

  testWidgets('una novela se abre en sus capítulos', (tester) async {
    await _abrir(tester, empezarEn: EnLaBiblioteca.novelas);
    await tester.pump();

    await tester.tap(find.text(Novela.tuky.titulo));
    await tester.pump();

    expect(find.byKey(const ValueKey('tuky')), findsOneWidget);
    // Y hay por dónde volver al estante.
    expect(find.byTooltip('Volver a las novelas'), findsOneWidget);
  });

  _elCatalogoDePinocchio();
  _lasNovelas();
}

/// El catálogo de Pinocchio, leído como lo lee la app.
///
/// No alcanza con que el archivo exista: tiene que tener los treinta y seis
/// capítulos, cada uno con su audio, su duración, su peso y su texto. Si
/// alguno viene vacío, en la app se ve una fila que no suena y no se sabe
/// por qué.
void _elCatalogoDePinocchio() {
  group('el catálogo de Pinocchio', () {
    late Lecturas catalogo;

    setUpAll(() async {
      // Con dart:io y no con rootBundle: en un archivo que además tiene
      // tests de widget, leer un asset con rootBundle no termina nunca
      // —el reloj es falso y esa espera nunca se resuelve— y el test se
      // cuelga doce minutos hasta que lo matan.
      catalogo = await RepositorioLecturas(
        leerAsset: (cual) async => File(cual).readAsStringSync(),
        archivo: Novela.pinocchio.archivo,
        clave: Novela.pinocchio.clave,
      ).cargar();
    });

    test('están los treinta y seis', () {
      expect(catalogo.lecturas.length, 36);
    });

    test('cada uno tiene todo lo que hace falta para sonar', () {
      for (final capitulo in catalogo.lecturas) {
        expect(capitulo.archivo, endsWith('.mp3'), reason: capitulo.titulo);
        expect(capitulo.segundos, greaterThan(0), reason: capitulo.titulo);
        expect(capitulo.bytes, greaterThan(0), reason: capitulo.titulo);
        expect(capitulo.renglones, isNotEmpty, reason: capitulo.titulo);
        expect(capitulo.titulo.trim(), isNotEmpty);
      }
    });

    test('los 2.882 renglones tienen su traducción', () {
      // Pinocchio se tradujo de a tandas y mientras tanto esto medía algo
      // más flojo —que ningún capítulo quedara a medias—, porque que
      // faltaran capítulos era lo esperado. Ya no falta ninguno, así que
      // ahora se mide lo que de verdad importa.
      //
      // Un renglón sin traducir no deja un hueco: el castellano va debajo
      // del italiano mientras suena, así que corre todos los que siguen y
      // el texto queda diciendo una cosa mientras la voz dice otra. Eso no
      // da ningún error y sólo se nota escuchando el capítulo entero.
      for (final capitulo in catalogo.lecturas) {
        for (final r in capitulo.renglones) {
          expect(r.tieneTraduccion, isTrue,
              reason: '${capitulo.titulo}: «${r.texto}»');
          expect(r.traduccion, isNot(r.texto), reason: capitulo.titulo);
        }
      }
    });

    test('los títulos dicen de qué va el capítulo, no el número romano', () {
      // Salían "II.", "III." cuando el título se sacaba del primer párrafo
      // de la página. Ahora salen del índice del libro.
      for (final capitulo in catalogo.lecturas) {
        expect(capitulo.titulo.length, greaterThan(12),
            reason: capitulo.titulo);
      }
      expect(catalogo.lecturas[3].titulo, contains('Grillo-parlante'));
    });

    test('se baja de donde dice el catálogo, y lo firma Collodi', () {
      expect(catalogo.base, contains('pinocchio-1'));
      expect(catalogo.deQuien, contains('Collodi'));
      expect(catalogo.donde(catalogo.lecturas.first), startsWith('https://'));
    });

    testWidgets('no se ofrece bajar los 131 MB de un saque',
        (tester) async {
      // Con las fábulas, "bajar todas" son 18 MB y es una comodidad. Con
      // Pinocchio son 131, y un botón que con un toque se lleva 131 MB de
      // datos no es una comodidad: es una trampa para el que lo toca en la
      // calle creyendo que es como el otro.
      usarPantallaDeCelular(tester);
      await tester.pumpWidget(MaterialApp(
        theme: Tema.datos,
        home: Scaffold(
          body: PantallaLecturas(
            repositorio: RepositorioLecturas(
              leerAsset: (cual) async => File(cual).readAsStringSync(),
              archivo: Novela.pinocchio.archivo,
              clave: Novela.pinocchio.clave,
            ),
            descargas: DescargasFalsas(),
            reproductor: ReproductorFalso(),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bajar todas'), findsNothing);
      // Y cada capítulo se sigue pudiendo bajar al tocarlo.
      expect(find.textContaining('Come andò che maestro Ciliegia'),
          findsOneWidget);
    });

    test('no se coló nada de Wikisource en el texto', () {
      // El número de página del libro escaneado, con su enlace de editar,
      // viene en el medio del texto: "gli era entrato addosso una gran
      // [p. 9 modifica]paura". Doscientos cuarenta renglones lo tenían, y
      // no se ve hasta leer una fábula entera.
      final sucia = RegExp(r'\[p\.|modifica|mw-parser|dc:title');
      for (final capitulo in catalogo.lecturas) {
        for (final renglon in capitulo.renglones) {
          expect(sucia.hasMatch(renglon.texto), isFalse,
              reason: '${capitulo.titulo}: ${renglon.texto}');
        }
      }
    });

    test('ningún renglón es tan largo que no se pueda seguir', () {
      // Collodi escribe frases larguísimas unidas por comas: la más larga
      // del libro son 2308 caracteres, dos minutos y medio de audio en un
      // solo renglón. Iluminar eso no dice dónde va el audio.
      for (final capitulo in catalogo.lecturas) {
        for (final renglon in capitulo.renglones) {
          expect(renglon.texto.length, lessThanOrEqualTo(260),
              reason: renglon.texto);
        }
      }
    });

    test('no hay audio sin texto en el medio de un capítulo', () {
      // **Este es el test que faltaba.** Todos los de arriba miran lo que
      // está en el catálogo; ninguno miraba lo que *falta*, y durante un
      // rato faltaron párrafos enteros de Collodi sin que se notara: el
      // texto que quedaba era impecable, solo que con agujeros. En el
      // capítulo 1 eran veintidós segundos donde se presenta maestro
      // Ciliegia, en el 16 veinticinco de la carrozzina. El audio los lee
      // y en la pantalla el renglón iluminado se queda clavado.
      //
      // Un párrafo que falta se ve así: un hueco entre el final de un
      // renglón y el arranque del siguiente. Con el texto completo el
      // hueco más grande de un capítulo es de 1,9 segundos —la pausa que
      // hace quien lee entre dos párrafos—, así que ocho segundos es
      // holgado para no saltar por una pausa larga y sigue agarrando
      // cualquier frase que se haya perdido.
      const cuantoSeAguanta = Duration(seconds: 8);

      // Acá hubo una excepción y ya no hace falta: el capítulo 33 tenía
      // veintiséis segundos donde el lector lee el cartel que anuncia el
      // espectáculo, y en Wikisource ese cartel no es texto sino la foto
      // del afiche escaneado —lo verifiqué en el wikitexto de la página
      // 247, que tiene solo la imagen—. Las palabras salieron de la
      // grabación, que es la única fuente que existe, y ahora el libro
      // entero pasa sin excepciones.
      var conTiempos = 0;

      for (final capitulo in catalogo.lecturas) {
        final marcados =
            capitulo.renglones.where((r) => r.desde != null).toList();
        if (marcados.isEmpty) continue;
        conTiempos++;

        for (var i = 0; i < marcados.length - 1; i++) {
          final termina = marcados[i].hasta ?? marcados[i].desde!;
          final arranca = marcados[i + 1].desde!;
          expect(arranca - termina, lessThan(cuantoSeAguanta),
              reason: '${capitulo.titulo}: entre "${marcados[i].texto}" y '
                  '"${marcados[i + 1].texto}" hay audio que no tiene '
                  'renglón');
        }
      }

      // Si ningún capítulo tuviera tiempos, el test pasaría sin mirar
      // nada y no se notaría.
      expect(conTiempos, greaterThan(0),
          reason: 'ningún capítulo tiene tiempos: este test no probó nada');
    });

    test('ni las leyendas ni los resúmenes son renglones', () {
      // El libro escaneado trae ilustraciones con su leyenda, y el resumen
      // de cada capítulo arriba. Nada de eso se lee en voz alta, así que
      // como renglón es un renglón que no se ilumina nunca.
      //
      // Los tres de acá abajo entraban por tres caminos distintos, y son
      // tres y no uno a propósito: la primera versión de este test miraba
      // una sola leyenda —justo una de las que ya estaban arregladas— y
      // pasaba en verde con las otras adentro. Un test que mira un caso
      // puntual de una familia de bugs no cubre la familia.
      const noVan = [
        // Leyenda en un cajón flotante al costado, no centrada.
        'Un grosso Falco venne a posarsi sul davanzale della finestra.',
        // Resumen del capítulo, colado en el medio del cuento.
        'Dopo cinque mesi di cuccagna, Pinocchio con sua grande meraviglia '
            'sente spuntarsi un bel pajo d’orecchie asinine, e diventa un '
            'ciuchino, con la coda e tutto.',
        'Pinocchio gettato in mare, è mangiato dai pesci, e ritorna ad '
            'essere un burattino come prima: ma mentre nuota per salvarsi, '
            'è ingoiato dal terribile Pesce-cane.',
        // Leyenda dentro de la tabla de la ilustración.
        'Il Can-barbone partì come un barbero.',
      ];
      for (final capitulo in catalogo.lecturas) {
        for (final renglon in capitulo.renglones) {
          expect(noVan, isNot(contains(renglon.texto)),
              reason: '${capitulo.titulo}: "${renglon.texto}" no se lee en '
                  'el audio');
        }
      }

      // Y lo que sí tiene que estar: las dos mitades del párrafo que la
      // ilustración partía al medio, pegadas.
      final texto16 =
          catalogo.lecturas[15].renglones.map((r) => r.texto).join(' ');
      expect(texto16, contains('cento pariglie di topini bianchi'));
      // La leyenda se va, pero la frase del cuento que repetía queda.
      expect(texto16, contains('venne a posarsi sul davanzale'));

      // El párrafo del capítulo 1 que se perdía entero: sin él, el audio
      // presenta a maestro Ciliegia y en la pantalla no pasa nada.
      final texto1 =
          catalogo.lecturas[0].renglones.map((r) => r.texto).join(' ');
      expect(texto1, contains('mastr’Antonio'));
      expect(texto1, contains('come una ciliegia matura'));

      // Y un diálogo que además es leyenda —el capítulo 9 ilustra la
      // pregunta y tres líneas después alguien la dice— tiene que quedar:
      // el control de que no se cuelen leyendas no puede borrar diálogo.
      final texto9 =
          catalogo.lecturas[8].renglones.map((r) => r.texto).join(' ');
      expect(texto9, contains('Vuoi darmi quattro soldi'));
    });

    test('lo que el libro centra y el audio lee no se tira', () {
      // La otra cara del test de arriba, y la que costó caro: por sacar
      // las leyendas se fue también el epitafio de la lápida del capítulo
      // 23, que el audio sí lee. Son nueve segundos de audio sin renglón.
      //
      // Lo peor no fue el bug sino cómo pasó: cuando agregué la regla que
      // se lo comía, verifiqué que el epitafio quedara. Después agregué
      // otra regla y no volví a mirarlo. Por eso está acá: para que la
      // próxima regla que saque adornos tenga que pasar por esto.
      final cap23 =
          catalogo.lecturas[22].renglones.map((r) => r.texto).join(' ');
      for (final linea in [
        'qui giace',
        'la bambina dai capelli turchini',
        'morta di dolore',
        'fratellino pinocchio',
      ]) {
        expect(cap23, contains(linea), reason: 'el epitafio de la lápida');
      }

      // El proverbio del capítulo 36 es la misma trampa: la ilustración lo
      // cita como leyenda y además está dicho en el cuento.
      final cap36 =
          catalogo.lecturas[35].renglones.map((r) => r.texto).join(' ');
      expect(cap36, contains('Chi ruba il mantello'));

      // El cartel del teatro del capítulo 33, que no sale de Wikisource
      // —ahí es la foto del afiche escaneado— sino de la grabación. Si
      // alguien reescribe el extractor y se olvida de volver a meterlo,
      // vuelven los veintiséis segundos de audio sin renglón.
      final cap33 =
          catalogo.lecturas[32].renglones.map((r) => r.texto).join(' ');
      expect(cap33, contains('Grande spettacolo di gala'));
      expect(cap33, contains('detto la stella della danza'));
      expect(cap33, contains('Il teatro sarà illuminato a giorno'));
    });

    test('ningún capítulo arranca encima de la presentación', () {
      // Adelante de cada grabación va el aviso de LibriVox —quién lee, de
      // qué libro—, que en Pinocchio son unos cuarenta segundos. Si el
      // primer renglón con tiempo arranca antes, se lo comió: queda
      // iluminado todo el aviso y dondeEmpiezaDeVerdad —con lo que la app
      // ofrece saltarlo— deja de servir.
      //
      // Pasaba en el capítulo 30: al renglón 1 le coincidía la palabra
      // "Pinocchio" del propio aviso, y como el arranque de un renglón es
      // el mínimo de sus coincidencias, arrancaba en el segundo 0,8.
      var conTiempos = 0;
      for (final capitulo in catalogo.lecturas) {
        final empieza = capitulo.dondeEmpiezaDeVerdad;
        if (empieza == null) continue;
        conTiempos++;
        expect(empieza, greaterThan(const Duration(seconds: 10)),
            reason: '${capitulo.titulo}: el primer renglón cae encima de la '
                'presentación de LibriVox');
      }
      expect(conTiempos, greaterThan(0),
          reason: 'ningún capítulo tiene tiempos: este test no probó nada');
    });

    test('el texto está partido en oraciones, no en párrafos', () {
      // En prosa un párrafo dura entre medio minuto y un minuto, y un
      // renglón iluminado de un minuto no dice dónde va el audio.
      final renglones =
          catalogo.lecturas.fold<int>(0, (n, c) => n + c.renglones.length);
      final segundos =
          catalogo.lecturas.fold<int>(0, (n, c) => n + c.segundos);
      expect(segundos / renglones, lessThan(12));
    });
  });
}

/// Que la lista de novelas diga la verdad sobre los catálogos.
///
/// Los capítulos están escritos en Novela y no se cuentan del catálogo
/// porque la portada de la Biblioteca los muestra antes de abrir nada, y
/// pinocchio.json pesa casi un mega: leerlo entero para escribir «36
/// capítulos» sería pagar eso cada vez que alguien entra a la sección.
/// El precio de esa decisión es que el número puede quedar viejo, y eso
/// es lo que mide este test.
void _lasNovelas() {
  group('las novelas', () {
    for (final novela in Novela.values) {
      test('${novela.name}: el catálogo tiene los capítulos que declara',
          () async {
        final catalogo = await RepositorioLecturas(
          leerAsset: (cual) async => File(cual).readAsStringSync(),
          archivo: novela.archivo,
          clave: novela.clave,
        ).cargar();

        expect(
          catalogo.lecturas.length,
          novela.capitulos,
          reason: 'cambió ${novela.archivo}: actualizá Novela.${novela.name}',
        );
      });
    }

    test('las tapas que declaran existen', () {
      for (final novela in Novela.values.where((n) => n.tapa.isNotEmpty)) {
        expect(
          File('assets/racconti/${novela.tapa}.jpg').existsSync(),
          isTrue,
          reason: '${novela.name}: falta ${novela.tapa}.jpg',
        );
      }
    });
  });
}
