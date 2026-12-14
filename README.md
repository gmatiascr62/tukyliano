# Tukyliano

App de Android para practicar italiano, hecha en Flutter.

La app vive entera en [`flutter_app/`](flutter_app). Antes hubo una versión en
Python/Kivy en la raíz del repo; se migró a Flutter y se sacó, así que si en
algún commit viejo aparecen `main.py` o `buildozer.spec`, son de esa.

## Las secciones

| Sección | Qué se practica |
|---|---|
| Frasi | Se lee una frase en español y se escribe en italiano. Corrige palabra por palabra, en verde y rojo. |
| Verbi | Conjugar: sale un verbo, un tiempo y una persona. Se contesta escribiendo o eligiendo entre cuatro formas del mismo verbo. |
| Articoli | El artículo que va con cada sustantivo. Se practican los determinados, los indeterminados (con los partitivos) o los dos mezclados, y un botón explica la tabla entera. |
| Preposizioni | Completar el hueco con la preposición, simple o articulada. Se elige con cuáles practicar (se pueden dejar dos prendidas y el resto apagadas) y un botón explica la tabla. |
| Via | El «via» que se le pega al verbo (andare via, buttare via). Se elige el verbo o se escribe la frase entera, y un botón explica cómo se usa. |
| Racconti | Cuentos para leer en italiano; se toca el renglón para ver la traducción y escucharlo. La novela ocupa un solo renglón de la lista y adentro están sus capítulos, cada uno con su tapa. |
| Chat | Charla con una IA que corre adentro del celular, sin internet. Corrige sobre la marcha y traduce lo que se ponga entre almohadillas. |

## Los datos van aparte

Los verbos, las frases, los sustantivos, las preposiciones, el via y los
cuentos no están en el código: viven en [tukylingo_repo](https://github.com/gmatiascr62/tukylingo_repo)
y la app los chequea al arrancar. **Agregar o corregir contenido no necesita un
APK nuevo**: se edita el JSON de ese repo, se le sube el número de `version` y
el celular se lo baja solo la próxima vez que abre la app.

Cada JSON tiene además una copia en `flutter_app/assets/`, que es la que se usa
la primera vez que se instala y cuando no hay internet. Las dos se editan
juntas: la de `assets/` es la que verifican los tests.

Lo único que sí necesita un APK nuevo son las cosas que están adentro del
código: una pantalla, un arreglo, o las ilustraciones de los cuentos
(`flutter_app/assets/racconti/`).

## Cómo se publica

Cada push a `main` que toque `flutter_app/` dispara
[el workflow](.github/workflows/build-apk-flutter.yml), que:

1. corre `flutter analyze` y compila el APK de release;
2. lo firma con la clave del proyecto (dos secretos del repo: `KEYSTORE_BASE64`
   y `KEYSTORE_PASSWORD`) y verifica que la huella sea la de siempre;
3. lo publica como Release, con el número de la corrida como versión.

La app mira esa Release al arrancar y avisa cuando hay una versión más nueva.

> La firma no se puede perder ni cambiar: Android solo deja actualizar una app
> si el APK nuevo está firmado igual que el instalado. Si cambiara, todos los
> que la tengan instalada tendrían que desinstalarla para poder actualizar.
> Por eso el build falla si la huella no coincide.

## La clave de la IA

La sección Chat usa **Gemini** (`gemini-flash-lite-latest`). La clave la pega el
usuario en la app y queda solo en el almacenamiento privado del celular:
**nunca va en el código ni en el repo**, que es público. Un test verifica que no
se cuele ninguna.

El chat necesita internet. Hubo una época en que el modelo corría adentro del
celular —Qwen primero, Gemma 3 1B después— para que anduviera sin conexión y
sin clave. Se volvió atrás: un modelo de mil millones de parámetros no conversa
lo bastante bien para enseñar. Medido con las mismas seis charlas y tres
respuestas por charla, el mejor de ellos contestó sobre lo que el alumno acababa
de decir 11 veces de 18. Está todo en el historial, en los PRs #101 a #142, por
si alguna vez los modelos chicos dan para esto.

## El audio del podcast

Los episodios se generan con **ElevenLabs**, y esto queda escrito acá porque ya
se perdió una vez: el dato no estaba en ningún archivo y hubo que reconstruirlo
leyendo los PRs #145 a #157.

```
voz del podcast    0LVgsGv7iIw8nIYdxLEw   (masculina italiana, elegida entre cuatro)
voz de las novelas 7itfebRFmfmZSBSR31JR   (elegida aparte, para que no se confundan)
modelo             eleven_turbo_v2_5
idioma             language_code: "it"
formato            mp3_44100_128
```

Son dos voces a propósito. Matías las comparó con el mismo párrafo de
Ferrante antes de elegir: la de las novelas lee un 13% más despacio —26,7
segundos contra 23,7 para el mismo texto—, que para una novela va bien y
para un podcast se arrastraría. Y sobre todo, que suenen distinto es lo
que deja saber de entrada si lo que estás escuchando es el podcast o un
cuento.

El `language_code` no es opcional: sin él el modelo no sabe que el texto es
italiano y dice *Leonardo*, *Michelangelo* y *Brunelleschi* con acento inglés.

Se pide con [`scripts/generar_podcast.py`](scripts/generar_podcast.py), que
escribe el MP3 y los tiempos de cada frase en `podcast.json`. **La clave no está
en el repo**: en la nube la inyecta el proxy del entorno, y fuera de ahí el
script lee `ELEVENLABS_API_KEY`. El ID de la voz sí puede estar, no da acceso a
nada.

Lo que importa de ese script es de dónde salen los tiempos. La pantalla marca la
frase que suena, y si a **una sola** le falta el tiempo la app descarta el audio
y lee el episodio con el motor de voz del celular. Los tiempos no se deducen:
ElevenLabs devuelve a qué segundo corresponde cada carácter del texto, y el
arranque de una frase es el tiempo de su primer carácter. Si el texto devuelto
no coincide carácter por carácter con el enviado, el script corta ahí en vez de
publicar tiempos inventados.

Deducirlos se probó de tres formas y las tres fallaron, así que no vale la pena
volver a intentarlo: pedirle los tiempos a Gemini por tramos pega todo al cero,
pedírselos del audio entero los estira un 17%, y detectar los silencios da 241
pausas para 141 frases porque también se respira en el medio.

**«Leonardo da Vinci» es la excepción**: el MP3 no salió de ese script, lo trajo
Matías ya hecho junto con una transcripción en SRT. Los tiempos del SRT solos no
alcanzan, porque corta a mitad de frase. Se usaron para saber cerca de qué segundo
cae cada frase, y el arranque exacto es el final de la pausa del audio que le
corresponde. No correr `generar_podcast.py leonardo.mp3`: pisaría esa grabación.

Los cuatro audios van adentro del APK (27 MB) a propósito: un podcast se escucha
sin internet y sin gastar datos. Si algún día son cuarenta episodios habrá que
bajarlos a demanda.

## Las novelas para escuchar

Las dos están en Escuchar, al lado de Pinocchio: «Tuky e il messaggio di domani»
y «Il segreto dei Ferrante». El texto es el de Racconti —no se escribe dos veces—,
las voces se hicieron en Colab y los MP3 se bajan de una rama por novela,
`audios-tuky` y `audios-ferrante`, que no hay que borrar ni mergear: no van en el
APK.

El catálogo con los tiempos lo arma un solo script para las dos:

```bash
python3 scripts/armar_novela.py tuky      CARPETA_DEL_COLAB
python3 scripts/armar_novela.py ferrante  CARPETA_DEL_COLAB
```

Si se corrige una frase en `racconti.json` hay que volver a correrlo, y si alguien
se olvida lo dice `flutter_app/test/catalogo_novela_test.dart`, que compara renglón
por renglón.

**Para sumar dibujos a un capítulo**: dejar los recortes en
`flutter_app/assets/<novela>/`, anotar en `DIBUJOS`, en ese script, con qué empieza
la frase de cada uno, y correrlo. Cada dibujo se ve justo arriba de su frase.

**El cuaderno que hace las voces** está en `scripts/ferrante_novela_colab.ipynb`
(Qwen3-TTS, GPU T4, clonado de voz). Se ejecuta entero: se frena una vez después
de hacer escuchar cuatro narradores, se pone el número del elegido en `VOZ`, en
la celda de abajo, y sigue. Deja en Drive, por capítulo, el MP3 y un
JSON con en qué segundo arranca cada fragmento, que es lo que come
`armar_novela.py`.

Ese cuaderno **no se edita a mano**: lo escribe

```bash
python3 scripts/armar_cuaderno_novela.py ferrante
```

a partir de `racconti.json`. En Colab no hay repo, así que el texto tiene que
viajar adentro del cuaderno, y una copia escrita a mano se queda vieja en
silencio. Lo único que cambia respecto de la novela son los años, que van con
letras porque «1990» el modelo lo lee mal; dos asserts comprueban que no se
pierda ni un renglón ni una palabra. Se verificó contra el cuaderno hecho a
mano que grabó la primera tanda: reproduce los 141 fragmentos idénticos.

**Para rehacer un capítulo solo** está `scripts/un_capitulo_colab.ipynb`, que
lo escribe `scripts/armar_cuaderno_capitulo.py`. Se le sube el `.txt` de un
capítulo y devuelve su mp3 y su json de tiempos. El `.txt` sale de

```bash
python3 scripts/armar_cuaderno_novela.py ferrante --txt CARPETA
```

—un renglón por frase, el primero es el título— así que es el mismo texto que
usa el cuaderno grande. Trocea igual que aquél: comprobado contra los 141
fragmentos de los diez capítulos.

**Cuidado con la primera palabra de un fragmento**: en la primera tanda de voces,
el modelo se comió «Riccardo» en cuatro de los seis fragmentos que empezaban con
esa palabra, y la dijo bien en todos los lugares donde iba en medio de la frase.
El control `sospechoso()` del cuaderno no lo agarra: perder nueve caracteres de
cien casi no mueve los caracteres por segundo. Si se nota una palabra faltante,
conviene correr el límite del fragmento para que no arranque con ella.

**Al reemplazar un audio por otro con el mismo nombre**: el que ya lo bajó se queda
con el viejo. La app da por bueno cualquier archivo que ya exista, sin mirar el
tamaño (`Descargas.bajar`), así que la voz vieja quedaría corriendo contra los
tiempos nuevos. Hay que borrar la descarga en la app y bajarla de nuevo.

## Correr los tests

```bash
cd flutter_app
flutter test
flutter analyze
```

Buena parte de los tests no prueban código sino contenido: que ninguna palabra
de un cuento salga de la nada sin estar glosada, que las conjugaciones de un
verbo sean las de ese verbo, que cada foto que nombra un cuento exista. Son los
que avisan cuando un JSON nuevo trae algo mal.
