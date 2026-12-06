// Qué hace el servidor con cada pedido.
//
// Está separado de index.js a propósito: acá no se nombra Cloudflare ni una
// vez. Todo lo de afuera —la base, el modelo, quién puede entrar, el reloj—
// llega por parámetro. Así esto se prueba entero con un `node --test`, sin
// cuenta, sin internet y sin gastar cuota.
//
// Y si algún día hay que mudar el servidor a otro lado, lo que cambia es
// index.js. Esto queda igual.

import { contenidos } from './charla.js';
import { ESCENAS } from './prompt.js';
import { preguntarle, FallaDelModelo } from './modelo.js';
import { devolverUno, elDiaDeHoy, loQueFalla, sumarUno } from './limites.js';
import { queSalioMal, salioBien } from './respuestas.js';

/** Si el código que mandaron sirve.
 *
 * Con la lista vacía entra cualquiera. Es así para poder probar el servidor
 * antes de tener a quién repartirle códigos, pero con el APK publicado deja
 * la puerta abierta: ver el README. */
export function puedeEntrar(codigo, permitidos) {
  if (permitidos.length === 0) return true;
  return permitidos.includes((codigo ?? '').trim());
}

/// Hasta acá llega un mensaje de la charla. Un alumno escribiendo en el
/// teclado del celular no se acerca ni de lejos: son unas cuatrocientas
/// palabras. Lo que sí pasa de acá es un texto pegado, y eso no es charlar.
const LARGO_DE_UN_MENSAJE = 2000;

/// Cuántos turnos de la charla se le mandan al modelo.
///
/// La app manda la conversación entera, y una charla larga crece sin
/// techo: más tokens, más espera y más cuota, de algo que el modelo ya no
/// mira porque no le entra. Se queda con los últimos, que es lo que
/// importa para contestar. Recortar y no rechazar es a propósito: el que
/// charló toda la tarde no tiene la culpa.
const CUANTOS_MENSAJES = 60;

/// El nombre con el que la app se identifica. Es un identificador que
/// arma ella sola, así que largo no puede ser.
const LARGO_DE_QUIEN = 200;

/** Lo que la app tiene que mandar, chequeado.
 *
 * Devuelve el pedido ya limpio, o null si no se entiende. Un pedido mal armado
 * no puede llegar al modelo: sería gastar cuota en algo que no va a servir. */
export function loQueMando(cuerpo) {
  if (cuerpo === null || typeof cuerpo !== 'object') return null;

  const { quien, codigo, escena, saludo, mensajes } = cuerpo;
  if (typeof quien !== 'string' || quien.trim() === '') return null;
  if (quien.length > LARGO_DE_QUIEN) return null;
  if (typeof saludo !== 'string' || saludo.trim() === '') return null;
  if (saludo.length > LARGO_DE_UN_MENSAJE) return null;
  if (!Array.isArray(mensajes) || mensajes.length === 0) return null;

  const limpios = [];
  for (const mensaje of mensajes) {
    if (mensaje === null || typeof mensaje !== 'object') return null;
    const { quien: deQuien, texto } = mensaje;
    if (deQuien !== 'yo' && deQuien !== 'ia') return null;
    if (typeof texto !== 'string' || texto.trim() === '') return null;
    if (texto.length > LARGO_DE_UN_MENSAJE) return null;
    limpios.push({ quien: deQuien, texto });
  }

  // El último tiene que ser del alumno: si no, no hay nada que contestar.
  if (limpios[limpios.length - 1].quien !== 'yo') return null;

  // Se recorta recién acá, con el último ya chequeado: si se recortara
  // antes, una charla larga podría quedar terminando en un turno de Tuky
  // y el modelo tendría que contestarse a sí mismo.
  const ultimos = limpios.slice(-CUANTOS_MENSAJES);

  // La escena puede no venir: un celular con un APK viejo no la manda. Eso
  // cae en la libre, que es lo que esa app cree que está haciendo.
  return {
    quien: quien.trim(),
    codigo,
    escena: typeof escena === 'string' ? escena.trim() : ESCENAS.libre,
    saludo,
    mensajes: ultimos,
  };
}

/** Atiende un pedido de charla. */
export async function atenderLaCharla(cuerpo, afuera) {
  const { base, ia, modelo, permitidos, topes, ahora } = afuera;

  const pedido = loQueMando(cuerpo);
  if (pedido === null) return queSalioMal('pedidoRaro');

  if (!puedeEntrar(pedido.codigo, permitidos)) {
    const vacio = (pedido.codigo ?? '').trim() === '';
    return queSalioMal(vacio ? 'sinCodigo' : 'codigoQueNoEs');
  }

  const hoy = elDiaDeHoy(ahora);
  const cuantos = await sumarUno(base, pedido.quien, hoy);
  const pasado = loQueFalla(cuantos, topes);
  if (pasado !== null) return queSalioMal(pasado);

  try {
    const dicho = await preguntarle(contenidos(pedido), ia, modelo);
    return salioBien(dicho);
  } catch (error) {
    // No recibió nada, así que no se le cobra. El contador del servidor
    // se queda con el intento: ver `devolverUno`.
    await devolverUno(base, pedido.quien, hoy);
    if (error instanceof FallaDelModelo) return queSalioMal(error.motivo);
    throw error;
  }
}
