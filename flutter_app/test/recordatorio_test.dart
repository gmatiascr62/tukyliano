import 'package:flutter_test/flutter_test.dart';
import 'package:tukyliano/logica/recordatorio.dart';

/// Cuándo tiene que sonar el aviso de los tres días.
///
/// Es la única parte del aviso que puede estar mal sin que se note: si la
/// cuenta se equivoca, en el celular no pasa nada —no hay error, no hay
/// pantalla en blanco—, simplemente no suena, o suena a las cuatro de la
/// mañana. Por eso la cuenta vive aparte del plugin y se prueba sola.
void main() {
  group('cuándo avisar', () {
    test('practicó hoy: suena en tres días a las siete', () {
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 3, 10),
        ahora: DateTime(2026, 3, 10, 10, 30),
      );
      expect(cuando, DateTime(2026, 3, 13, 19));
    });

    test('practicó hace dos días: suena mañana', () {
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 3, 8),
        ahora: DateTime(2026, 3, 10, 10),
      );
      expect(cuando, DateTime(2026, 3, 11, 19));
    });

    test('se cuenta desde el último día, no desde que abrió la app', () {
      // El que practicó hace dos días y abre la app sin practicar tiene
      // que recibir el aviso mañana, no dentro de tres días: si se
      // contara desde que abre, abrir la app todos los días sin hacer
      // nada correría el aviso para siempre y no sonaría nunca.
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 3, 8),
        ahora: DateTime(2026, 3, 10, 23, 59),
      );
      expect(cuando.day, 11);
    });

    test('el momento justo de hoy a las siete todavía vale', () {
      // Practicó hace exactamente tres días y son las diez de la mañana:
      // el aviso es hoy a las siete, que todavía no pasó.
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 3, 7),
        ahora: DateTime(2026, 3, 10, 10),
      );
      expect(cuando, DateTime(2026, 3, 10, 19));
    });

    test('si ese momento ya pasó, se cuenta desde ahora', () {
      // Mismo caso pero a las ocho de la noche: la hora ya pasó. Avisar
      // por algo que pasó no sirve, así que se corre a tres días.
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 3, 7),
        ahora: DateTime(2026, 3, 10, 20),
      );
      expect(cuando, DateTime(2026, 3, 13, 19));
    });

    test('el que estuvo un mes afuera no queda sin aviso', () {
      // Si se devolviera un momento pasado, el plugin lo descartaría y
      // este no volvería a recibir nada nunca más.
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 2, 1),
        ahora: DateTime(2026, 3, 10, 12),
      );
      expect(cuando, DateTime(2026, 3, 13, 19));
    });

    test('el que nunca practicó también recibe el aviso', () {
      final cuando = cuandoAvisar(
        ultimoDia: null,
        ahora: DateTime(2026, 3, 10, 12),
      );
      expect(cuando, DateTime(2026, 3, 13, 19));
    });

    test('nunca cae en el pasado, se mire desde donde se mire', () {
      final ahora = DateTime(2026, 3, 10, 12);
      for (var atras = 0; atras < 400; atras++) {
        final cuando = cuandoAvisar(
          ultimoDia: ahora.subtract(Duration(days: atras)),
          ahora: ahora,
        );
        expect(
          cuando.isAfter(ahora),
          isTrue,
          reason: 'con el último día hace $atras días cayó en $cuando',
        );
      }
    });

    test('siempre a las siete de la tarde, nunca de madrugada', () {
      // El momento en que se cumplen los tres días es la hora a la que
      // practicó, que puede ser cualquiera. Una notificación que
      // despierta no trae a nadie de vuelta.
      for (var hora = 0; hora < 24; hora++) {
        final cuando = cuandoAvisar(
          ultimoDia: DateTime(2026, 3, 10),
          ahora: DateTime(2026, 3, 10, hora),
        );
        expect(cuando.hour, horaDelAviso);
        expect(cuando.minute, 0);
      }
    });

    test('cruza el fin de mes sin inventar un 32', () {
      final cuando = cuandoAvisar(
        ultimoDia: DateTime(2026, 1, 30),
        ahora: DateTime(2026, 1, 30, 12),
      );
      expect(cuando, DateTime(2026, 2, 2, 19));
    });
  });

  group('lo que dice el aviso', () {
    test('el título nombra los días, que es la única noticia', () {
      expect(tituloDelAviso, contains('$diasParaElAviso días'));
    });

    test('el texto no reta ni habla de lo perdido', () {
      // "Perdiste la racha" es una mala noticia para el que ya se fue, y
      // además todavía no es cierta cuando el aviso suena: a los tres
      // días la racha está cortada, sí, pero el que vuelve no recupera
      // nada igual. Lo que tiene que decir es lo que cuesta volver.
      for (final palabra in ['perdiste', 'perdés', 'abandonaste']) {
        expect(textoDelAviso.toLowerCase(), isNot(contains(palabra)));
      }
    });
  });
}
