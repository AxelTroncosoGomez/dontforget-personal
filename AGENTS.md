# AGENTS.md

Guia de desarrollo y skills para D4G (dont4get-personal).

## Proyecto

D4G es una app Android personal (Flutter + Kotlin) que rechaza llamadas entrantes segun reglas de numero exacto, prefijo o patron con comodines. Package id `fyi.dont4get`, dominio `dont4get.fyi`. La UI esta en Flutter y la pieza nativa en Kotlin (`CallScreeningService`, `RoleManager` y un `MethodChannel`).

- `lib/main.dart`: shell con `NavigationDrawer` (Inicio, Llamadas, Ajustes), pantalla de bloqueo, reglas y diagnosticos.
- `lib/call_blocking.dart`: wrapper del `MethodChannel` `dontforget/call_blocking`.
- `lib/block_rule.dart` y `lib/call_diagnostics.dart`: modelos Dart.
- `android/app/src/main/kotlin/fyi/dont4get/CallRules.kt`: normalizacion y matching (exacto, prefijo, comodin `*` y `?`).
- `CallBlockerService.kt`: servicio de filtrado; `RuleStore.kt`: reglas en SharedPreferences; `CallLogStore.kt`: ultima llamada analizada; `MainActivity.kt`: canal nativo y rol de Android.
- `lib/data/services/app_database.dart`: base SQLite local `d4g.db` con `sqflite`; `lib/data/repositories/todo_repository.dart`: CRUD de tareas; `lib/domain/models/todo_item.dart`: modelo `TodoItem`.
- `lib/ui/features/todo/`: `TodoViewModel` (`ChangeNotifier`) y `TodoPage` para la seccion TODO del sidebar; `lib/ui/core/widgets/bottom_padding.dart`: padding inferior reutilizable.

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

En un clon nuevo, si falta `android/gradlew` (la plantilla de Flutter lo ignora), correr `flutter build apk --debug` una vez para que Flutter regenere el wrapper de Gradle.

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

- Cambios de UI en `lib/main.dart`: leer `flutter-ui-essentials` antes y cerrar con `flutter-improve-design` si se busca pulir diseno.
- Nuevos widgets o flujos: `flutter-add-widget-test`; flujos completos: `flutter-add-integration-test`.
- Cambios en `CallRules`, `RuleStore` o modelos Dart: `dart-add-unit-test` y `dart-run-static-analysis`.
- Pantallas grandes, sidebar o tablets: `flutter-build-responsive-layout`; errores de layout: `flutter-fix-layout-issues`.
- Crecimiento del proyecto: seguir `flutter-apply-architecture-best-practices`.
- Dependencias: `dart-resolve-package-conflicts`; cobertura: `dart-collect-coverage`.

## Releases

Los releases se generan con tags `vX.Y.Z` y el workflow `.github/workflows/release.yml`. Antes de crear el tag hay que actualizar la version base en `pubspec.yaml` para que coincida (por ejemplo `version: 1.2.0+4`), hacer commit y subir el cambio.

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
