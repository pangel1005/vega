# vega_flutter

La pantalla de Vega con el aspecto «Cristal» (estilo iOS), dibujada con Flutter y su biblioteca Cupertino dentro de la
app de Android. Flutter solo dibuja: el micrófono, la cámara, el enlace con el PC y los servicios siguen en Kotlin.
El puente está en `android/app/src/main/java/com/asistente/personal/ui3/FlutterBridge.kt`.

- `lib/link.dart`: el canal con Kotlin (estado en JSON, imágenes, pulsos de la voz; salen los toques).
- `lib/home.dart`: el inicio. `lib/settings.dart`: la hoja de Ajustes. `lib/face.dart`: la cara (la de `Face2.kt`).
- `lib/ios.dart`: colores del sistema, la letra (Inter), los símbolos (`cupertino_icons`) y el material de cristal.

El cristal es el «cristal líquido» de iOS 26 de [`liquid_glass_widgets`](https://pub.dev/packages/liquid_glass_widgets)
(MIT): refracta lo de detrás con sombreadores (en Android con Impeller). Como pide Apple, va en lo que flota (dock,
botones, notificación, widgets, controles de Ajustes) y no en el contenido. El fondo es un degradado de malla de
[`mesh`](https://pub.dev/packages/mesh) (BSD-3).

Capturas a 800 × 360 dp: `flutter test --update-goldens` (quedan en `test/capturas/`).

Antes de compilar la app de Android hace falta `flutter pub get` aquí (lo hace `scripts/android-install.ps1`).
El kit de Flutter va en `%USERPROFILE%\flutter`.
