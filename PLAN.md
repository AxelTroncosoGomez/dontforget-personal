# Plan: bloqueo de llamadas 600 723 (primer MVP de dontforget)

## Objetivo

App Android personal que bloquea automaticamente las llamadas entrantes cuyos numeros comienzan con "+56 600 723 XXX". Toda la UI se escribe en Flutter y Kotlin se usa solo para la pieza nativa que Android exige (servicio de filtrado y rol del sistema). Este primer MVP hace solo eso; la base queda preparada para crecer mas adelante a Android + web.

## Decisiones de stack

- UI y logica de presentacion: Flutter 3.38.6 / Dart 3.10.7.
- Filtrado de llamadas: Kotlin nativo dentro del modulo android (CallScreeningService, RoleManager, MethodChannel). Esta pieza no se puede reemplazar por Flutter ni por Rust.
- Web, backend y nucleo en Rust: fuera de este MVP. Si mas adelante hay panel web o backend, se disena aparte; Rust es candidato para el backend, no para la UI.
- Android: minSdk 29 (Android 10), compileSdk y targetSdk 36, Kotlin de la plantilla Flutter, Gradle wrapper.
- Sin permisos adicionales: solo el rol ROLE_CALL_SCREENING; no se piden READ_PHONE_STATE ni READ_CALL_LOG.

## Alcance del MVP

Dentro:

- Pantalla unica con el estado del rol ("Bloqueo activado" / "Bloqueo desactivado") y un boton para activarlo mediante el dialogo del sistema.
- Texto fijo con el prefijo bloqueado: "+56 600 723 XXX".
- Servicio nativo que intercepta cada llamada entrante, normaliza el numero y bloquea si coincide con el prefijo.
- Bloqueo antes de que suene, sin notificacion ni registro en el historial del telefono (skipCallLog y skipNotification).
- Refresco del estado al volver a la app.

Fuera:

- Web, backend, cuentas, base de datos, sincronizacion.
- Historial o contador de llamadas bloqueadas.
- Prefijos configurables, modo silencioso vs rechazo configurable, bloqueo de privados.
- iOS, Play Store, base de datos tipo Truecaller.
- Notificaciones, foreground service, servicios de accesibilidad.

## Comportamiento de bloqueo

- El numero entrante se obtiene de `details.handle` (Uri `tel:+56600723XXX`), se deja solo digitos y, si empieza con `0056`, se quita el `00` inicial.
- Coincide si los digitos empiezan con `56600723` (formato E.164) o con `600723` (operadora que entrega el numero sin codigo de pais).
- Si coincide: `CallResponse.Builder().setDisallowCall(true).setRejectCall(true).setSkipCallLog(true).setSkipNotification(true)`.
- Si no coincide: `setDisallowCall(false)`.
- Comportamiento por defecto: rechazo de red (el que llama escucha ocupado o cae a buzon segun operadora). El bloqueo local silencioso queda como alternativa de una linea si se prefiere.
- Limitaciones conocidas: llamadas con numero privado u oculto no coinciden; operadoras que alteran el numero no se detectan; solo una app puede tener el rol de filtrado a la vez (al activar esta se lo quita a Truecaller o al telefono de Google si lo tuvieran).

## Componentes tecnicos

### Android nativo (Kotlin)

- `android/app/src/main/AndroidManifest.xml`: declarar `CallBlockerService` con `android:permission="android.permission.BIND_SCREENING_SERVICE"` y filtro `android.telecom.CallScreeningService`.
- `CallBlockerService.kt`: implementa `onScreenCall` y responde con `respondToCall`.
- `CallRules.kt`: normalizacion y matching del numero, funciones puras y testeables.
- `MainActivity.kt`: `MethodChannel` `dontforget/call_blocking` con `isRoleHeld` y `requestRole` usando `RoleManager`.

### Flutter

- `lib/main.dart`: `MaterialApp` con una sola pantalla (estado, boton y prefijo).
- `lib/call_blocking.dart`: wrapper del MethodChannel y observacion de `AppLifecycleState.resumed` para refrescar el estado.

### Pruebas

- Test JVM de `CallRules`: `+56600723123`, `600723123`, `+56 600 723 123`, `0056600723123`, y no coincidencias como `+56912345678`, `56600724123` o `600724123`.
- Prueba manual en telefono real Android 10 o superior: activar el rol, ver el dialogo del sistema, confirmar que una llamada 600 723 no suena y que una llamada normal si suena. En emulador solo se podria simular con `adb emu gsm call`, no hay AVD creado y no reproduce el comportamiento real de la operadora.

## Entorno y compilacion

- Corregir la configuracion de Flutter con `flutter config --jdk-dir /home/ubuntu/jdk` (`flutter doctor` apunta a un JDK inexistente en `/home/ubuntu/java/17.0.13+11`).
- Ya instalados: Flutter 3.38.6, Dart 3.10.7, JDK 17, Android SDK 36, build-tools 36.0.0 y NDK 28.2. Revisar licencias de Android si `flutter doctor` las reclama.
- El repo ya existe en `~/proyectos/dontforget-personal` con git inicializado y `origin`; no hay que crear repositorio, ni ejecutar `gh repo create` ni `git init`. Solo se genera el esqueleto Flutter dentro de esa carpeta con `flutter create --org cl.axel --project-name dontforget .`.
- APK: primero debug con `flutter build apk --debug` para probar; despues release firmado con keystore propia para instalaciones estables.
- Instalacion: `adb install` por USB con depuracion activa, o copiando el APK al telefono. Ahora no hay telefono conectado (`adb devices` vacio).

## Orden de trabajo

1. Corregir la configuracion de Flutter/JDK y crear el esqueleto Flutter en el repo.
2. Ajustar minSdk 29, manifiesto y declaracion del servicio.
3. Implementar `CallRules`, `CallBlockerService` y el MethodChannel.
4. Implementar la pantalla Flutter y el refresco al reanudar la app.
5. Escribir tests unitarios del matcher y correr `flutter analyze` y los tests de Gradle.
6. Compilar el APK e instalarlo en el telefono.
7. Probar llamadas reales: coincidencia bloqueada, no coincidencia permitida y revocacion del rol.

## Decisiones pendientes

- Modelo y version de Android del telefono: debe ser Android 10 o superior.
- Nombre visible de la app y package id (propuesta: "Bloqueo 600" o "Don't Forget" con package `cl.axel.dontforget`; el proyecto Dart se llamaria `dontforget`).
- Comportamiento al bloquear: rechazo de red por defecto o bloqueo local silencioso.
- Forma de instalacion y prueba: USB con adb o APK copiado a mano.

## Riesgos y notas

- Si el telefono tiene Android 9 o inferior, este enfoque no sirve sin convertir la app en telefono predeterminado; se descarta.
- Si algun dia se publica en Play Store, el rol de filtrado de llamadas tiene politicas y declaracion especiales; para uso personal por sideload no hay problema.
- La web no puede bloquear llamadas: si se agrega, sera un panel de reglas e historial con backend y queda fuera de este MVP.
