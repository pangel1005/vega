pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    // Flutter (el módulo `:flutter`) añade sus propios repositorios: se prefieren estos, pero no se prohíben aquellos.
    repositoriesMode.set(RepositoriesMode.PREFER_SETTINGS)
    repositories {
        google()
        mavenCentral()
        // El motor de Flutter.
        maven("https://storage.googleapis.com/download.flutter.io")
    }
}

rootProject.name = "asistente-android"
include(":app")

// El aspecto «Cristal» se dibuja con Flutter: el módulo está en `vega_flutter/` (hace falta `flutter pub get` allí antes de compilar).
apply(from = File(settingsDir.parentFile, "vega_flutter/.android/include_flutter.groovy"))
