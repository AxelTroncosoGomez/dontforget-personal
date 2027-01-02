# AGENTS.md

Guia de desarrollo y skills para D4G (dont4get-personal).

## Proyecto

D4G es una app Android personal (Flutter + Kotlin) de uso diario: finanzas, pagos del mes, tareas, notas, recordatorios, timer y cronometro, y bloqueo de llamadas. Package id `fyi.dont4get`, dominio `dont4get.fyi`. Los datos se guardan localmente en el telefono.

- `lib/main.dart` y `lib/app_services.dart`: arranque y dependencias. Los tests reemplazan piezas de `AppServices`.
- `lib/ui/features/shell/`: sidebar, cambio de tema y navegacion. Para sumar una seccion se agrega un valor a `Section` y su pagina en `AppShell`.
- `lib/ui/features/<seccion>/`: cada seccion con su pagina y su view model (`ChangeNotifier`).
- `lib/ui/core/`: tema (`app_theme.dart`), formatos de dinero y fechas, y widgets compartidos (`MoneyField`, `DateField`, `ReceiptField`, `MonthBar`, `Notice`, `FormActionBar`).
- `lib/data/services/app_database.dart`: SQLite `d4g.db`. Todo cambio de esquema sube `databaseVersion` y agrega su paso en `_onUpgrade`, sin perder datos.
- `lib/data/repositories/`: tareas, notas, pagos del mes, movimientos, recordatorios, ajustes y buscador.
- `DB.MD`: esquema y reglas de la base. Se actualiza junto con cada cambio de esquema.
- `android/app/src/main/kotlin/fyi/dont4get/`: `CallRules.kt`, `CallBlockerService.kt`, `RuleStore.kt` y `CallLogStore.kt` (llamadas); `ClockState.kt`, `ClockStore.kt`, `ClockService.kt`, `ClockAlarmReceiver.kt` y `ClockBubble.kt` (tiempo, alarma y burbuja); `Reminders.kt`, `ReminderTimes.kt` y `ReminderReceiver.kt` (recordatorios y avisos de pagos, que leen `d4g.db` sin abrir la app); `Digest.kt` (resumen y tareas olvidadas); `BackgroundAccess.kt` (permisos del telefono para avisar con la app cerrada); `OpenRequest.kt` (abrir una seccion desde un aviso); `ReceiptFiles.kt` (comprobantes y paginas PDF); `BankApp.kt` (abrir la app del banco); `MainActivity.kt` (canales).

## Reglas de negocio

- El saldo es global: todos los ingresos menos todos los gastos y los pagos del mes marcados como pagados.
- Un pago del mes vence el dia 1 del mes siguiente y esta atrasado desde el dia 2. Cada pago cuenta desde su mes `since`; los anteriores no son atraso.
- Un pago es una cuenta (la paga el usuario) o una suscripcion (se cobra sola). La suscripcion nunca atrasa ni avisa como pago pendiente: desde su dia de cobro pide confirmar el monto y solo entonces baja el saldo.
- El repositorio es publico: numeros de cliente y datos del usuario se escriben en la app, nunca en el codigo ni en los tests.
- El navegador de pagos solo abre https y solo llena el numero de cliente en sitios conocidos. No se guardan claves ni se saltan verificaciones. Los archivos que entrega un sitio se copian a Descargas y quedan adjuntos al pago.
- Quitar un pago lo desactiva: deja de pedirse y sus pagos hechos siguen en el saldo.
- Los pagos pendientes se avisan el ultimo dia del mes, el dia 1 y el dia 2, a las 10:00 salvo que se cambie en Ajustes.
- Una tarea de prioridad alta sin cambios en 5 dias genera una pregunta, como mucho una vez por semana.
- El resumen sale cada dia o los lunes, a las 09:00 salvo que se cambie en Ajustes, y solo si hay algo que contar.
- Los telefonos Xiaomi pueden borrar los avisos al cerrar la app si no tiene inicio automatico. El codigo no puede saber si esta activado: se guia al usuario y se hace una prueba.
- El dinero son pesos chilenos enteros y se muestra como `$45 000` con `formatClp`.
- Los dias se guardan como texto `yyyy-MM-dd`.
- Android no entrega al filtro las llamadas de contactos ni las de numero oculto.

## Diseno

- Un solo acento, verde petroleo. Rojo para gastos, atrasos y errores, ambar para pendientes. Sin degradados ni sombras.
- Listas con divisores en vez de tarjetas. Un numero grande por pantalla como protagonista.
- IBM Plex Sans, con cifras tabulares en montos y tiempos. Los colores salen siempre del tema, nunca escritos en una pantalla.

## Entorno (Ubuntu 24)

- Flutter 3.38.6 y Dart 3.10.7.
- JDK 17 en `/home/ubuntu/jdk`; ejecutar una vez `flutter config --jdk-dir /home/ubuntu/jdk`.
- Android SDK 36, build-tools 36.0.0 y NDK 28.2.13676358.
- Kotlin 2.2.20 via plugin de Gradle; no hace falta instalar `kotlinc`.
- Firma release: `android/key.properties` y `android/app/d4g-release.jks` son locales y no se versionan. Sin ellos el build usa firma debug. Respaldarlos aparte para actualizar la app con la misma firma.

## Comandos

```bash
flutter pub get
flutter analyze
flutter test
cd android && ./gradlew testDebugUnitTest
flutter build apk --release
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`.

Para probar en el telefono sin tocar los datos reales, `flutter build apk --release -P preview=true` genera "D4G Prueba", que se instala al lado de la app. Para verla en un navegador, `flutter build web -t dev/main_web.dart --no-web-resources-cdn` y servir `build/web`; ahi no hay avisos, llamadas, timer ni comprobantes.

En un clon nuevo, si falta `android/gradlew` (la plantilla de Flutter lo ignora), correr `flutter build apk --debug` una vez para que Flutter regenere el wrapper de Gradle.

Las librerias de las pruebas Kotlin se bajan con `./gradlew downloadTestLibraries`; las pruebas no descargan nada. Al cambiar la version de Robolectric hay que actualizar las versiones de `android-all-instrumented` en `android/app/build.gradle.kts`. El workflow `checks.yml` corre todo en cada push a `main` y deja la cache que usan los releases.

## Skills instaladas

Estan en `.agents/skills/` (copia local versionada en git) y fijadas en `skills-lock.json`. OpenCode y agentes compatibles las detectan desde la raiz del proyecto.

### UI y experiencia (kamranbekirovyz/skills)

- `flutter-ui-essentials`: usarla antes de crear o cambiar pantallas, widgets, formularios, listas, campos de texto, fechas, numeros y areas tactiles.
- `flutter-improve-design`: usarla para revisar el codigo y detectar mejoras de diseno/UX con un plan de implementacion.

### Flutter (flutter/agent-plugins, antes flutter/skills)

- `flutter-apply-architecture-best-practices`: estructurar o refactorizar la app en capas UI, logica y datos.
- `flutter-add-widget-test`: escribir tests de widgets con `WidgetTester` (render, taps, texto, scroll).
- `flutter-add-integration-test`: agregar pruebas de integracion y flujos con `integration_test`.
- `flutter-build-responsive-layout`: adaptar layouts a movil, tablet y escritorio con `LayoutBuilder`, `MediaQuery`, `Expanded` y `Flexible`.
- `flutter-fix-layout-issues`: corregir overflows y errores de constraints.

### Dart (dart-lang/skills)

- `dart-add-unit-test`: escribir y organizar tests unitarios de logica Dart.
- `dart-collect-coverage`: generar reporte de cobertura LCOV.
- `dart-run-static-analysis`: ejecutar `dart analyze` y `dart fix --apply` antes de cerrar cambios.
- `dart-use-pattern-matching`: aplicar pattern matching y switch expressions de Dart 3.
- `dart-resolve-package-conflicts`: resolver conflictos de dependencias cuando `pub get` falla.

## Cuando usar cada una

- Cambios de UI en `lib/ui/`: leer `flutter-ui-essentials` antes y cerrar con `flutter-improve-design` si se busca pulir diseno.
- Nuevos widgets o flujos: `flutter-add-widget-test`; flujos completos: `flutter-add-integration-test`.
- Cambios en `CallRules`, `RuleStore` o modelos Dart: `dart-add-unit-test` y `dart-run-static-analysis`.
- Pantallas grandes, sidebar o tablets: `flutter-build-responsive-layout`; errores de layout: `flutter-fix-layout-issues`.
- Crecimiento del proyecto: seguir `flutter-apply-architecture-best-practices`.
- Dependencias: `dart-resolve-package-conflicts`; cobertura: `dart-collect-coverage`.

## Releases

Los releases se generan con tags `vX.Y.Z` y el workflow `.github/workflows/release.yml`. Antes de crear el tag hay que actualizar la version base en `pubspec.yaml` (por ejemplo `version: 1.2.0+4`) y `SettingsPage.version` para que coincidan, hacer commit y subir el cambio.

```bash
git tag v1.2.0
git push origin v1.2.0
```

El workflow valida el tag, corre `flutter analyze`, `flutter test`, compila el APK release firmado, corre los tests Kotlin, verifica la firma, genera `D4G-<version>.apk` y `D4G-<version>.apk.sha256`, y publica el GitHub Release con notas automaticas. El versionName sale del tag y el versionCode es `major * 10000 + minor * 100 + patch`.

Secrets requeridos en GitHub: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` y `ANDROID_KEY_ALIAS`. Para cargarlos desde un computador con `gh` autenticado y la keystore local:

```bash
base64 -w0 android/app/d4g-release.jks | gh secret set ANDROID_KEYSTORE_BASE64
grep '^storePassword=' android/key.properties | cut -d= -f2- | gh secret set ANDROID_KEYSTORE_PASSWORD
grep '^keyPassword=' android/key.properties | cut -d= -f2- | gh secret set ANDROID_KEY_PASSWORD
grep '^keyAlias=' android/key.properties | cut -d= -f2- | gh secret set ANDROID_KEY_ALIAS
```

## Reinstalar o actualizar skills en otro computador

Requisito: Node con `npx`. El repo ya incluye `.agents/skills/` y `skills-lock.json`, asi que al clonar no hace falta reinstalar; si falta la carpeta, restaurar con:

```bash
npx -y skills install
```

Instalacion desde cero (las mismas que estan en el repo):

```bash
npx -y skills add kamranbekirovyz/skills -p -a opencode --copy --no-gitignore -y -s flutter-improve-design -s flutter-ui-essentials
npx -y skills add flutter/skills -p -a opencode --copy --no-gitignore -y -s flutter-add-widget-test -s flutter-apply-architecture-best-practices -s flutter-build-responsive-layout -s flutter-fix-layout-issues -s flutter-add-integration-test
npx -y skills add dart-lang/skills -p -a opencode --copy --no-gitignore -y -s dart-add-unit-test -s dart-collect-coverage -s dart-run-static-analysis -s dart-use-pattern-matching -s dart-resolve-package-conflicts
```

Verificar o actualizar:

```bash
npx -y skills list
npx -y skills check -p
npx -y skills update -p -y
```

Notas:

- `flutter/skills` redirige actualmente a `flutter/agent-plugins`; el lock registra el origen real.
- Los comandos usan `-a opencode` y `--copy`; si se usa otro agente, cambiar `-a` por el nombre soportado o usar `-a universal`.
- `--no-gitignore` mantiene las skills versionadas en git.

## Convenciones de git y redaccion

- Commits con dos `-m`: titulo y cuerpo en ASCII, sin saltos de linea dentro de cada `-m`; sin emojis, comillas tipograficas, em dash ni simbolos decorativos.
- No hacer push ni publicar sin pedido explicito.
- Parrafos de prosa en una sola linea, sin envolver a mano.
- Codigo y documentacion en ASCII; evitar em dash, flechas unicode y puntos suspensivos de un solo caracter.
- Comentarios breves en ingles solo donde aportan; sin separadores decorativos.
- Los textos visibles al usuario no nombran piezas internas ni detalles de infraestructura.
