import java.util.Base64
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release: credenciales en android/key.properties (fuera de control de
// versiones, junto a la keystore android/nb-books-release.jks). Si el archivo no
// existe (p. ej. otra máquina sin la keystore), la build de release recae en la
// firma debug para no bloquear el desarrollo.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()

// Edición de tienda: `flutter build appbundle --dart-define=NB_STORE=true`. Flutter
// pasa las definiciones a Gradle en base64; con NB_STORE=true el release fusiona
// src/tienda/AndroidManifest.xml, que retira los permisos del actualizador directo.
val edicionTienda: Boolean = (project.findProperty("dart-defines") as String?)
    ?.split(",")
    ?.any { String(Base64.getDecoder().decode(it)) == "NB_STORE=true" } == true
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.nbbooks.nb_books_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.nbbooks.nb_books_mobile"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    sourceSets {
        getByName("release") {
            if (edicionTienda) manifest.srcFile("src/tienda/AndroidManifest.xml")
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 reduce y ofusca el código de release; las clases que Android
            // instancia por reflexión se conservan en proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// El motor de lectura se compila aparte (`dart run tool/motor.dart`). Un motor
// anterior a su codigo se empaqueta sin avisar y falla en el telefono, al llamarlo
// o, peor, haciendo lo de antes: aqui se para la compilacion.
val motorAlDia by tasks.registering {
    val nativo = rootProject.file("../native")
    val fuentes = fileTree(nativo) {
        include("src/**", "vendor/**", "Cargo.toml", "Cargo.lock")
    }
    val motores = listOf("arm64-v8a", "armeabi-v7a", "x86_64")
        .map { file("src/main/jniLibs/$it/libnb_books_motor.so") }
    doLast {
        val ultima = fuentes.files.maxOf { it.lastModified() }
        val viejo = motores.firstOrNull { !it.exists() || it.lastModified() < ultima }
        if (viejo != null) {
            throw GradleException(
                "El motor de lectura falta o es anterior a su codigo (${viejo.parentFile.name}). " +
                    "Ejecuta: dart run tool/motor.dart",
            )
        }
    }
}
tasks.named("preBuild") { dependsOn(motorAlDia) }

// Todos los APK de una version llevan el mismo versionCode, 10000 + n. Por defecto
// `flutter build apk --split-per-abi` numera abi * 1000 + n (arm64-v8a = 2000 + n),
// y como el actualizador baja el APK de la arquitectura, a quien instalo el
// universal Android le rechazaba la actualizacion (INSTALL_FAILED_VERSION_DOWNGRADE).
// Con el mismo numero se puede pasar de cualquiera a cualquiera, tambien desde la
// 1.0.0, cuyo universal es el 10001.
androidComponents {
    onVariants { variant ->
        variant.outputs.forEach { it.versionCode.set(10000 + flutter.versionCode) }
    }
}
