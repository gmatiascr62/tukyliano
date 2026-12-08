/// Cuándo avisarle al que dejó de practicar.
///
/// Esto es sólo la cuenta. Quién la muestra y cómo la programa Android
/// está en `datos/avisos.dart`, y acá no se sabe nada de eso: así la
/// regla —la única parte que puede estar mal sin que se note— se prueba
/// sin plugin, sin celular y sin esperar tres días.
library;

/// A los cuántos días sin practicar avisa.
const int diasParaElAviso = 3;

/// A qué hora del día cae el aviso.
///
/// Las siete de la tarde y no el momento exacto en que se cumplen los tres
/// días: ese momento es la hora a la que practicó la última vez, que
/// puede ser las tres de la mañana. Una notificación que despierta no
/// trae a nadie de vuelta.
const int horaDelAviso = 19;

/// El momento en que tiene que sonar el aviso.
///
/// Se cuenta desde [ultimoDia], el último día que practicó. Si de ahí
/// sale un momento que ya pasó —el que estuvo una semana sin venir y
/// abre la app hoy— se cuenta desde [ahora]: avisar por algo que ya
/// pasó no sirve, y dejarlo sin aviso lo deja afuera para siempre.
///
/// Con [ultimoDia] en null —nunca practicó— también se cuenta desde
/// [ahora]: bajó la app, la abrió, y si en tres días no volvió el aviso
/// es justo para eso.
DateTime cuandoAvisar({DateTime? ultimoDia, required DateTime ahora}) {
  final desde = ultimoDia ?? ahora;
  final cuando = DateTime(
    desde.year,
    desde.month,
    desde.day + diasParaElAviso,
    horaDelAviso,
  );
  if (cuando.isAfter(ahora)) return cuando;
  return DateTime(
    ahora.year,
    ahora.month,
    ahora.day + diasParaElAviso,
    horaDelAviso,
  );
}

/// El título del aviso.
const String tituloDelAviso = 'Van 3 días que no practicás';

/// El renglón de abajo.
///
/// No reta y no mide: dice lo que cuesta volver. "Perdiste la racha" es
/// una mala noticia para el que ya se fue, y además todavía no es cierta
/// cuando el aviso suena.
const String textoDelAviso = 'Con una lección volvés a estar en carrera 🇮🇹';
