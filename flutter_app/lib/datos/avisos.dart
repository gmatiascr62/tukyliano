import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as zonas;
import 'package:timezone/timezone.dart' as tz;

import '../logica/recordatorio.dart';
import 'progreso.dart';

/// Quién sabe poner y sacar el aviso de Android.
///
/// Es una interfaz y no la clase directa para que los tests puedan mirar
/// qué se programó sin levantar el plugin: en un test de Dart no hay
/// Android, y el plugin no contesta.
abstract class Avisos {
  /// Deja todo listo y pide permiso si hace falta. Devuelve si se puede
  /// avisar: el que dice que no al permiso usa la app igual.
  Future<bool> preparar();

  /// Deja un solo aviso programado para [cuando], pisando el anterior.
  Future<void> programar(DateTime cuando);

  /// Saca el aviso que hubiera.
  Future<void> apagar();
}

/// Pone el aviso donde corresponde según lo que diga el progreso.
///
/// Se llama al arrancar y cada vez que la app pasa a segundo plano, que
/// es cuando el que estuvo practicando suelta el teléfono: ahí el último
/// día ya está al día y el aviso se corre tres días para adelante.
Future<void> acomodarElAviso(Avisos avisos, Progreso progreso) async {
  await avisos.programar(
    cuandoAvisar(
      ultimoDia: progreso.ultimoDiaPracticado,
      ahora: DateTime.now(),
    ),
  );
}

/// El de verdad, el que habla con Android.
class AvisosDeAndroid implements Avisos {
  AvisosDeAndroid({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// El número del aviso. Siempre el mismo: programar otro con el mismo
  /// número pisa el anterior, que es justo lo que se quiere. Nunca tiene
  /// que haber dos avisos esperando.
  static const int _cual = 1;

  static const String _canal = 'vuelta';

  final FlutterLocalNotificationsPlugin _plugin;

  bool _listo = false;

  @override
  Future<bool> preparar() async {
    try {
      zonas.initializeTimeZones();
      // El huso del celular. Sin esto todo cae en UTC y el aviso de las
      // siete de la tarde suena a las cuatro, que en Argentina es de
      // madrugada: el error no se ve hasta que suena.
      final huso = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(huso.identifier));

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      // Desde Android 13 el permiso se pide y se puede decir que no.
      final permitido = await android?.requestNotificationsPermission();
      _listo = permitido ?? true;
    } catch (error) {
      // Que no se pueda avisar no puede impedir usar la app.
      debugPrint('No se pudo preparar el aviso: $error');
      _listo = false;
    }
    return _listo;
  }

  @override
  Future<void> programar(DateTime cuando) async {
    if (!_listo) return;
    try {
      await _plugin.cancel(id: _cual);
      await _plugin.zonedSchedule(
        id: _cual,
        title: tituloDelAviso,
        body: textoDelAviso,
        scheduledDate: tz.TZDateTime.from(cuando, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _canal,
            'Volver a practicar',
            channelDescription:
                'Avisa cuando pasaron tres días sin practicar italiano.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        // Inexacto a propósito. El exacto necesita SCHEDULE_EXACT_ALARM,
        // que Google mira con lupa al publicar y que acá no se justifica:
        // un recordatorio de tres días no se arruina porque suene a las
        // siete y cuarto en vez de a las siete.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error) {
      debugPrint('No se pudo programar el aviso: $error');
    }
  }

  @override
  Future<void> apagar() async {
    try {
      await _plugin.cancel(id: _cual);
    } catch (error) {
      debugPrint('No se pudo sacar el aviso: $error');
    }
  }
}
