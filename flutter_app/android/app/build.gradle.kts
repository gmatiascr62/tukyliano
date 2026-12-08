plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // Tiene que ser IGUAL al applicationId de abajo, aunque el sufijo
    // ".flutter" sea feo. No es cosmético.
    //
    // El namespace es el paquete bajo el que queda registrada la tabla de
    // recursos del APK. El applicationId es el nombre con el que Android
    // conoce a la app, y es lo que devuelve getPackageName().
    //
    // Cuando no coinciden, cualquier biblioteca que busque un recurso en
    // tiempo de ejecución con getIdentifier(nombre, tipo, getPackageName())
    // recibe 0, porque pregunta por un paquete que en la tabla no existe. Y
    // así buscan sus íconos audio_service y muchas otras.
    //
    // Eso tuvo al audio en segundo plano sin andar durante seis versiones: el
    // ícono daba 0, construir el botón de la notificación tiraba "You must
    // specify an icon resource id to build a CustomAction", la excepción
    // reventaba el aviso entero y nunca se llegaba al startForeground. El
    // servicio quedaba corriendo de fondo, sin notificación, y Android
    // cortaba el audio.
    //
    // Cambiar el applicationId no era opción: es la identidad de la app para
    // Android y cambiarlo obligaría a desinstalar y reinstalar. Mover el
    // namespace no le cambia nada al usuario.
    namespace = "org.gmatiascr62.tukyliano.flutter"
    // 37 a mano en vez del que trae Flutter (36), porque
    // flutter_local_notifications pide compilar contra 37 o más.
    //
    // Esto NO cambia nada para el que ya tiene la app instalada:
    // compileSdk es contra qué APIs se compila, y es independiente de
    // targetSdk —que opta por comportamientos nuevos de Android— y de
    // minSdk —que decide en qué celulares se puede instalar—. Los dos
    // siguen siendo los que trae Flutter.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Lo exige flutter_local_notifications, aunque no se usaran
        // notificaciones programadas: sin esto el APK no compila. Es lo
        // que le deja usar las clases de fecha y hora de Java 8 en los
        // Android viejos, que es con lo que programa la alarma.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // El sufijo ".flutter" viene de cuando esta app y la versión Kivy
        // tenían que convivir en el mismo celular. La Kivy ya no está, pero el
        // identificador se queda igual: para Android es el nombre de la app, y
        // cambiarlo la convertiría en otra distinta. Quien la tenga instalada
        // tendría que desinstalarla y volver a instalarla a mano, perdiendo la
        // clave de la IA, y el aviso de actualización no serviría para ese
        // salto (instalaría una segunda app al lado). No vale ese precio por
        // un nombre que no se ve: el que se ve es el label de arriba.
        applicationId = "org.gmatiascr62.tukyliano.flutter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // La firma de verdad. Android solo deja actualizar una app si el APK nuevo
    // está firmado con la misma clave que el instalado, así que sin esto cada
    // build sería una app distinta y habría que desinstalar para actualizar.
    //
    // El archivo de la firma NUNCA va en el repo, que es público: lo arma el
    // workflow a partir de un secreto de GitHub. Cuando no está (compilando
    // en una máquina cualquiera) se sigue firmando con la de debug, así
    // `flutter build` funciona igual.
    val archivoFirma = file("tukyliano.jks")
    val claveFirma = System.getenv("TUKYLIANO_KEYSTORE_PASSWORD")
    val hayFirmaPropia = archivoFirma.exists() && !claveFirma.isNullOrEmpty()

    if (hayFirmaPropia) {
        signingConfigs {
            create("tukyliano") {
                storeFile = archivoFirma
                storePassword = claveFirma
                keyAlias = "tukyliano"
                keyPassword = claveFirma
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hayFirmaPropia) {
                signingConfigs.getByName("tukyliano")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
