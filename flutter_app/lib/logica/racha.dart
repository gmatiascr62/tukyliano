/// Lo que va en la mitad izquierda de la barra de abajo del mapa.
///
/// Acá estuvieron las luces, y antes de las luces una semana dibujada.
/// Se volvió a la semana a pedido de Matías, así que conviene dejar
/// escrito el argumento con el que había perdido, porque sigue siendo
/// cierto: **la semana cuenta días y las luces contaban lecciones**, y lo
/// que hace avanzar es la lección. Se puede sostener una racha entrando a
/// practicar dos minutos sin terminar nada.
///
/// También estuvo acá `loQueSigue`, que armaba el renglón "Seguís en
/// Olbia · Di dove sei?" con la primera lección sin hacer del camino.
/// Matías lo sacó: no quiere la frase, sólo los días. Con eso la pantalla
/// dejó de nombrar la lección que toca en ningún lado — el mapa muestra
/// la ciudad encendida y nada más—, que es el precio y está tomado a
/// propósito.
library;

/// Lo que dice el cartelito debajo del número de la racha.
///
/// En cero no dice "0 días", que es una forma de retar: dice qué hacer
/// hoy, que es lo único que cambia el número.
String comoVaLaRacha(int racha) => switch (racha) {
  0 => 'Arrancá hoy',
  1 => 'día practicando',
  _ => 'días seguidos',
};
