# pirry_ledger_core

Paquete Dart compartido por las dos apps Flutter de Pirry Ledger:
`pirry-ledger-admin` (administración) y `pirry-ledger-standard` (caja). Este
README explica qué contiene, cómo funciona por dentro, por qué está diseñado así
y cómo verificarlo.

Este repositorio **no es una aplicación**: no tiene `main()` ni pantallas de
negocio. Se compila como dependencia dentro de cada app.

## Índice

1. [Qué contiene y qué no](#1-qué-contiene-y-qué-no)
2. [Por qué existe](#2-por-qué-existe)
3. [Dónde encaja en el ecosistema](#3-dónde-encaja-en-el-ecosistema)
4. [Estructura del código](#4-estructura-del-código)
5. [Cómo funciona](#5-cómo-funciona)
6. [Cómo lo consume cada app](#6-cómo-lo-consume-cada-app)
7. [Decisiones de diseño y su fuente](#7-decisiones-de-diseño-y-su-fuente)
8. [Dependencias](#8-dependencias)
9. [Cómo ejecutar y verificar](#9-cómo-ejecutar-y-verificar)
10. [Qué prueban las 28 pruebas](#10-qué-prueban-las-28-pruebas)
11. [Límites conocidos y puntos abiertos](#11-límites-conocidos-y-puntos-abiertos)
12. [Preguntas frecuentes](#12-preguntas-frecuentes)
13. [Glosario](#13-glosario)
14. [Historial de verificación](#14-historial-de-verificación)

## 1. Qué contiene y qué no

**Contiene:**

- Cliente HTTP con manejo uniforme de respuestas, errores y expiración de sesión.
- Errores controlados que la interfaz puede mostrar sin exponer detalles internos.
- Almacenamiento cifrado del token de sesión.
- Autenticación: login, restauración al abrir la app, cierre de sesión y cambio de contraseña.
- Caché local de las fotos del catálogo, con sincronización incremental.
- Tema visual común y la marca Pirry.

**No contiene:**

- Reglas de negocio. Las decide el backend, y la app solo muestra estados confirmados por el servidor.
- Pantallas ni repositorios de facturas, deudas, reportes o usuarios. Viven en cada app.
- La URL del backend. Llega desde fuera al compilar la app.

## 2. Por qué existe

Las dos apps hablan con el mismo backend y tienen que comportarse igual en lo
sensible: cómo se guarda el token, cómo se interpretan los errores y cómo se
verifica una foto descargada. Si cada app implementara eso por separado:

- Las dos copias podrían divergir.
- Una corrección de seguridad aplicada en una app no llegaría a la otra.
- La revisión de ese código se duplicaría.

Por eso ese código vive en un único paquete. La decisión de que el código
compartido de las apps viva en este repositorio separado, y no en el backend, está
registrada en la documentación del backend (decidida el 9 de noviembre de 2026).

Consecuencias que conviene tener presentes:

- Un cambio aquí afecta a las dos apps, así que hay que verificar ambas.
- Las apps lo consumen de dos formas distintas (sección 6), por lo que no siempre
  reciben la misma versión.

## 3. Dónde encaja en el ecosistema

```
                 Backend (C#/.NET)
          pirry-ledger-backend: fuente de la verdad
        reglas, estados, permisos y datos
                          ▲
                          │  JSON sobre HTTPS, token Bearer
                          │
               pirry_ledger_core  (este repositorio)
          HTTP · errores · token · sesión · fotos · tema
                 ▲                              ▲
                 │ dependencia                  │ dependencia
                 │                              │
     pirry-ledger-standard              pirry-ledger-admin
     caja (tablet)                      administración
```

El backend es la única fuente de verdad. El core solo transporta, protege y
presenta lo que el backend confirma.

## 4. Estructura del código

| Ruta | Qué hace |
|---|---|
| `lib/config/env.dart` | Lee `API_BASE_URL` desde `--dart-define` y valida que exista. |
| `lib/core/http/api_client.dart` | `ApiClient`: único punto de salida de las peticiones HTTP. |
| `lib/core/http/api_exception.dart` | `ApiException`: error con mensaje controlado. |
| `lib/core/storage/secure_token_storage.dart` | Guarda el token en almacenamiento cifrado. |
| `lib/features/auth/data/auth_models.dart` | `MeResponse`: datos del usuario que devuelve `/me`. |
| `lib/features/auth/data/auth_repository.dart` | Login, logout, `/me` y cambio de contraseña. |
| `lib/features/auth/presentation/auth_controller.dart` | `AuthState`, `AuthController` y los providers base. |
| `lib/features/media/` | Caché de fotos: modelos, cliente remoto, caché, sincronización, miniatura, repositorio de administración y providers. |
| `lib/ui/pirry_theme.dart` | Tema común y `PirryBrand`. |
| `test/` | 28 pruebas en 4 archivos (sección 10). |

No hay un archivo de exportación único. Las apps importan rutas internas, por
ejemplo `package:pirry_ledger_core/core/http/api_client.dart`.

## 5. Cómo funciona

### 5.1 La URL del backend

`Env.apiBaseUrl` se lee con `String.fromEnvironment('API_BASE_URL')` y no tiene
valor por defecto. `Env.validate()` lanza un error si falta, y cada app lo llama
al arrancar. Así una compilación sin URL falla de inmediato y no a mitad de un cobro.

La URL no se escribe en el código porque cambia entre entornos. No se considera
un secreto, porque cualquier valor compilado en un APK puede leerlo quien tenga
el archivo. El token sí es secreto.

### 5.2 Cliente HTTP (`ApiClient`)

Cada petición pasa por el mismo camino:

1. Construye la URL: la base de `API_BASE_URL` más la ruta.
2. Si hay un token guardado, añade `Authorization: Bearer <token>`.
3. Aplica un tiempo máximo: 15 s para abrir la conexión, 30 s para JSON,
   60 s para descargas y 120 s para subidas.
4. Traduce los fallos de red a mensajes en español: tiempo agotado, sin conexión
   y error de red genérico.
5. Traduce la respuesta:
   - **2xx:** devuelve el JSON decodificado, o `null` si el cuerpo está vacío.
   - **401:** borra el token, avisa al router (`onUnauthorized`) y lanza el error.
   - **Otro código:** lanza `ApiException` con el mensaje controlado del backend.

Métodos: `get`, `post`, `put`, `delete`, `putMultipart` (el archivo va en el
campo `file`) y `downloadBytes` (descarga de URL firmada, **sin** cabecera
`Authorization`).

El cliente acepta un `http.Client` inyectado para probar respuestas sin red.
`dispose()` cierra el cliente, también cuando fue inyectado.

### 5.3 Errores controlados (`ApiException`)

Campos: `message`, `statusCode`, `code` y `details`.

- `message` es solo el campo `message` del JSON del backend. Si el cuerpo no es
  JSON o no lo trae, se usa un mensaje genérico en español.
- `toString()` devuelve `message`, así que mostrar el error no expone nada más.
- `details` solo se llena para el código `UnfinishedInvoices` (cierre de jornada
  bloqueado) y únicamente con `invoiceId`, `issuerId` e `issuerName`. Si la lista
  llega incompleta o mal formada, se descarta completa para no mostrar un bloqueo
  parcial. Las listas son inmutables.

Motivo: el backend no expone trazas, rutas ni consultas (RD-07 y RD-08), y el
cliente tampoco las deja pasar.

En el login, un 401 se traduce a «Correo electrónico o contraseña incorrectos.».
El mensaje no revela si el correo existe.

### 5.4 Sesión y token

**Qué es el token.** Una credencial opaca. El backend la genera al iniciar sesión
(32 bytes aleatorios codificados en base64url) y guarda solo su SHA-256. El core
nunca la interpreta ni la decodifica. Por eso no depende de JWT (ADR 001 del
backend, sección 7).

**Dónde se guarda.** `SecureTokenStorage` usa `flutter_secure_storage` con
`encryptedSharedPreferences` en Android. Cada app usa su propia clave
(`pirry_ledger_admin_token` o `pirry_ledger_standard_token`), para que dos apps
instaladas en el mismo dispositivo no se pisen. El token nunca se escribe en logs
ni en `SharedPreferences`.

**Qué devuelve `/me`.** `MeResponse` contiene nombre, correo, rol y `branchId`.
La sucursal es opcional, para admitir respuestas anteriores que no la traían.

**Flujos del `AuthController`:**

- **Login** (`login(email, password)`):
  1. `POST /api/auth/login` devuelve `{ token }`. Si responde 401, no se guarda
     nada y se muestra el mensaje genérico.
  2. Se guarda el token.
  3. `GET /me` devuelve nombre, correo, rol y sucursal.
  4. La sesión queda autenticada.

  El token se guarda **antes** de consultar `/me`. Si `/me` falla justo después,
  el token queda guardado y el estado muestra el error. Al abrir la app de nuevo,
  `init()` intentará restaurarlo.

- **Restauración al abrir** (`init()`):
  - Sin token: la sesión queda vacía.
  - Con token, se consulta `GET /me`:
    - Respuesta correcta: la sesión se restaura.
    - 401: se borra el token y la sesión queda vacía.
    - Error de red o del servidor: el token **se conserva**, el estado expone el
      error y la app puede reintentar llamando a `init()`.

- **Cierre de sesión** (`logout()`): intenta `POST /api/auth/logout`, ignora
  cualquier error y siempre borra el token local. Si no hay red, la sesión local
  se cierra, pero la revocación en el servidor no queda confirmada.

- **Cualquier 401 en cualquier petición:** borra el token, vacía el estado y la
  app vuelve al login.

- **Cambio de contraseña** (`POST /api/auth/change-password`): según el backend,
  cambiar la contraseña incrementa `CredentialVersion` (ADR 001) y eso invalida
  las sesiones abiertas. La respuesta no trae un token nuevo, y el core no borra
  el token tras el cambio. La siguiente petición autenticada debería recibir 401
  y cerrar la sesión. Este comportamiento no está verificado en dispositivo (sección 11).

### 5.5 Fotos del catálogo (ADR 015)

**Por qué existe este mecanismo.** Las fotos son privadas: no hay URL pública.
El backend firma cada descarga y la firma caduca a los 15 minutos. La app no debe
pedir firmas en cada apertura ni descargar todo el catálogo cada vez.

**Reglas del backend** (ADR 015 del backend): formatos JPEG, PNG o WebP; máximo
5 MiB; los metadatos se quitan en el servidor; la versión (`version`) es el
SHA-256 de los bytes guardados y la calcula el servidor, no el cliente.

**Flujo de `ProductImageCache.sync()`:**

1. Lee el manifiesto local, que contiene la última `revision` guardada.
2. Llama a `POST /api/billing/product-images/sync` con `{ since: revision }`, o
   con `{}` si todavía no hay revisión.
3. El servidor responde con `fullSync`, la `revision` nueva, las altas (`upserts`,
   cada una con `imageKey`, `version` y `signedUrl`) y las bajas (`removed`).
4. La app aplica los cambios:
   - Si `fullSync` es `true`, borra todas las imágenes locales.
   - Aplica primero las **bajas**.
   - Después aplica cada **alta**: la descarga de su `signedUrl` **sin token**,
     calcula su SHA-256 y lo compara con `version`. Si coincide, la guarda como
     `<version>.jpg`, `.png` o `.webp` y borra el archivo anterior de esa clave.
   - Al final escribe el manifiesto con la nueva revisión.

**Respuestas de error que el core maneja:**

- **400** con cursor: el servidor no reconoce la revisión. Se borra la caché y se
  pide el catálogo completo.
- **403** al descargar: la firma caducó. Se borra la caché y se pide una
  sincronización completa para obtener firmas nuevas.
- **Foto que no coincide con su SHA-256:** se lanza `ProductImageIntegrityException`.
  La sincronización se interrumpe y **no se guarda la nueva revisión**, así que la
  siguiente sincronización vuelve a pedir los mismos cambios.

**Dónde se guarda.** En el directorio de soporte de la app
(`getApplicationSupportDirectory()`), dentro de la carpeta `product-images`. Android
no lo borra solo, a diferencia del directorio temporal. El token nunca se escribe
ahí, y hay una prueba que lo verifica.

**Qué ve la interfaz:**

- `syncProductImages` devuelve `true` o `false` y **nunca** lanza el error a la
  pantalla. Si falla, el catálogo se muestra sin imágenes y la venta sigue.
- `ProductImageThumbnail` dibuja siempre desde el archivo local, nunca desde la
  URL firmada. Si no hay archivo, muestra un icono de marcador.

**Quién sube las fotos.** Solo la app Admin, con `ProductImagesAdminRepository`:
`PUT` y `DELETE` sobre `/api/admin/products/{id}/image`, con el archivo en el campo
`file`. Standard solo sincroniza y muestra.

### 5.6 Tema visual

`pirryTheme()` define la base Material 3 común:

- Rojo `#D91E18` como color primario, amarillo `#FFC20E` como semilla y color del
  botón flotante, y negro `#0A0A0A` para el texto.
- Superficies blancas, bordes suaves y tarjetas redondeadas.
- Botones con área mínima de 48 × 48 píxeles, pensada para uso táctil en tablet.

`PirryBrand` dibuja la marca: el icono `lunch_dining_rounded` y el nombre. Cada
app extiende este tema en su propio archivo: `admin_theme.dart` y
`standard_theme.dart`.

## 6. Cómo lo consume cada app

| Aspecto | `pirry-ledger-admin` | `pirry-ledger-standard` |
|---|---|---|
| Cómo depende del core | `path: ../pirry-ledger-core`, con `dependency_overrides` en `pubspec_overrides.yaml`. Usa siempre la copia local. | `git`, commit `0ba1b69857bc7f5506d007f1432de85172007e21`. Usa solo ese commit. |
| Clave del token | `pirry_ledger_admin_token` | `pirry_ledger_standard_token` |
| Rol que atiende | `Administrator`. Un usuario `Standard` queda bloqueado después del login. | `Standard` |
| Fotos | Sube, reemplaza, quita y muestra. | Sincroniza y muestra. |
| Arranque | `Env.validate()`, sustituye el almacenamiento por el de Admin y llama a `init()` desde `app.dart`. | `Env.validate()`, sustituye el almacenamiento por el de Standard y llama a `init()` desde `main.dart`. |

**Consecuencia:** cuando cambia el core, Admin lo usa de inmediato porque lee la
copia local. Standard solo recibe el cambio cuando alguien actualiza el commit
fijado en su `pubspec.yaml`.

## 7. Decisiones de diseño y su fuente

| # | Decisión | Motivo | Fuente |
|---|---|---|---|
| 1 | Token opaco y no JWT | Cerrar sesión, cambiar la contraseña o desactivar una cuenta debe invalidar sesiones ya emitidas. Con JWT, el servidor igualmente tendría que consultar una lista de revocación. | ADR 001 del backend |
| 2 | Token en almacenamiento cifrado, con una clave por app | Nunca en texto plano. Evita que dos apps del mismo dispositivo se pisen. | `secure_token_storage.dart` |
| 3 | URL pasada con `--dart-define` | Cambiar de entorno sin tocar el código. La app no arranca si falta. | `env.dart` |
| 4 | Solo mensajes controlados en los errores | Ninguna traza, ruta ni consulta llega a la pantalla. | RD-07, RD-08; `api_exception.dart` |
| 5 | Las descargas firmadas no llevan token | La firma ya es la credencial. Entregar el token a un tercero lo expondría. | ADR 015 del backend; `api_client.dart` |
| 6 | Comprobar el SHA-256 antes de guardar | Lo guardado debe ser exactamente lo que el servidor prometió. | ADR 015 del backend, sección 4 |
| 7 | La revisión la emite el servidor | El cliente no puede hacer que el servidor olvide un cambio. Se descartó que el cliente enviara la lista de lo que ya tiene. | ADR 015 del backend, sección 8 |
| 8 | Caché de fotos en el directorio de soporte | Android borra el directorio temporal. | `product_image_cache.dart` |
| 9 | Una foto que falla no bloquea la venta | Las fotos son informativas: el cobro no depende de ellas. | `product_image_sync.dart`; README de Standard |
| 10 | El código compartido vive en un repositorio separado | Una sola fuente para la lógica sensible de las apps. | Decisión del 9 de noviembre de 2026 en la documentación del backend |
| 11 | El backend decide las reglas de negocio | La app solo muestra estados que el servidor confirmó. | `AGENTS.md` del proyecto móvil |

## 8. Dependencias

| Paquete | Restricción | Para qué |
|---|---|---|
| `http` | `^1.2.2` | Cliente HTTP. En las pruebas se sustituye por `MockClient`. |
| `flutter_secure_storage` | `^9.2.2` | Guardar el token cifrado. |
| `flutter_riverpod` | `^2.6.1` | Providers y estado (`StateNotifier`). |
| `crypto` | `^3.0.8` | SHA-256 de las fotos descargadas. |
| `path_provider` | `^2.1.6` | Directorio de soporte para la caché. |

Dev: `flutter_test` y `flutter_lints ^4.0.0`.

## 9. Cómo ejecutar y verificar

**Requisitos.** Flutter con Dart `^3.13.5`, según `pubspec.yaml`. La verificación de
este README usó Flutter 3.47.7 (Dart 3.13.5).

**Verificar el paquete** (desde la carpeta del core, en PowerShell):

```powershell
flutter pub get
flutter analyze
flutter test
```

Resultado observado: `flutter analyze` responde `No issues found!`, y
`flutter test` responde `All tests passed!` con 28 pruebas.

**Probar el core dentro de una app.** El core no arranca solo. Para ejecutar la
app Admin con el core local:

```powershell
cd ..\pirry-ledger-admin
flutter run --dart-define=API_BASE_URL=<URL_DEL_BACKEND>
```

Sustituye `<URL_DEL_BACKEND>` por la dirección que indique el equipo. No escribas
esa dirección en el repositorio.

## 10. Qué prueban las 28 pruebas

| Archivo | Qué comprueba |
|---|---|
| `test/core/http/api_client_errors_test.dart` | Errores con código y detalles públicos. Listas mal formadas descartadas completas. Respuestas que no son JSON. Un 401 limpia la sesión. Un fallo de red conserva el token. Respuestas correctas y vacías. |
| `test/features/auth/presentation/auth_controller_test.dart` | Restauración de sesión con y sin conexión. Descarte del token rechazado por el servidor. Conservación del token ante una indisponibilidad. Sucursal restaurada junto con el usuario. Cambio de cuenta. Sin token, la sesión queda vacía. |
| `test/features/auth/data/auth_models_test.dart` | Lectura de `branchId` y compatibilidad con respuestas anteriores sin sucursal. |
| `test/features/media/product_image_cache_test.dart` | Sincronización completa y con revisión. Orden de bajas antes que altas. Rechazo de una foto con SHA-256 incorrecto. Revisión inválida (400) y firma caducada (403). El token no se guarda en la caché. |

Todas las pruebas usan dobles en memoria o `MockClient`. No hay red ni backend real.

## 11. Límites conocidos y puntos abiertos

- **Verificación en dispositivo pendiente.** La prueba de cierre con datos reales
  en Android no está hecha.
- **Cambio de contraseña y sesión.** Según el backend, cambiar la contraseña
  invalida la sesión actual, y el core no borra el token al cambiar. Lo esperable
  es que la siguiente petición reciba 401 y la app vuelva al login. Falta
  verificarlo en dispositivo y decidir si la app debe avisar o cerrar la sesión
  de inmediato.
- **Cierre de sesión sin conexión.** La sesión local se borra, pero el servidor no
  confirma la revocación.
- **Login y `/me`.** Si `/me` falla justo después de guardar el token, el token
  queda guardado (sección 5.4).
- **Versión.** `VERSION` dice `1.0.2` y `pubspec.yaml` dice `1.1.0`. El archivo
  `VERSION` no se actualizó al subir la versión del `pubspec`. Hay que decidir cuál
  es la fuente de verdad.
- **Texto distinto en las apps.** Los READMEs de Admin y Standard dicen que una
  foto que no coincide «se descarta». El código del core interrumpe toda la
  sincronización y no avanza la revisión (sección 5.5). El código es la referencia,
  y esos READMEs deben corregirse.
- **Standard fija un commit.** Standard usa `0ba1b69…`. Un cambio en el core solo
  llega a Standard cuando se actualiza ese commit.
- **Pruebas sin red real.** Las pruebas HTTP usan `MockClient`. El contrato de
  `GET /me` se contrastó con el backend en la revisión `1fa48d2`.

## 12. Preguntas frecuentes

- **¿Por qué no JWT?** Porque el servidor tiene que poder invalidar sesiones ya
  emitidas, y para eso necesita consultar estado de todas formas (ADR 001 del backend).
- **¿Por qué el core no interpreta el token?** Porque es opaco. Si el mecanismo
  cambia, el cambio queda en el backend y el core no tiene que modificarse.
- **¿Por qué las fotos no llevan el token?** Porque la URL firmada ya es la
  credencial. Enviar el token a Cloudflare R2 lo expondría.
- **¿Por qué no hay base de datos local?** Solo se guardan el token y la caché de
  fotos. Las escrituras locales o sin conexión cambian el modelo de seguridad y la
  forma de reconciliar con el servidor. Las reglas del proyecto exigen aprobación
  antes de introducirlas.
- **¿Por qué los repositorios de facturas o usuarios no están en el core?** El
  propio código lo indica: «Repositorios de usuarios y permisos viven en cada app,
  no en el core». Cada app tiene su alcance y sus pantallas.

## 13. Glosario

- **Token opaco:** credencial que no contiene datos legibles. El servidor la busca
  para saber quién hace la petición.
- **Bearer:** esquema de la cabecera `Authorization: Bearer <token>`.
- **CredentialVersion:** número del backend que cambia al cambiar la contraseña, el
  rol o al desactivar una cuenta. Invalida las sesiones anteriores.
- **Revisión (cursor):** número que emite el servidor para las fotos. El cliente lo
  guarda y lo envía para pedir solo lo que cambió.
- **Alta y baja:** en la sincronización, una foto nueva o actualizada, o una foto que
  ya no existe.
- **URL firmada:** enlace temporal, de 15 minutos, para descargar una foto privada.
- **SHA-256 (`version`):** huella de los bytes de la foto. El servidor la calcula y
  el cliente la comprueba.
- **`--dart-define`:** forma de pasar un valor a la app al compilarla.
- **Dependencia por ruta o por Git:** `path:` usa una carpeta local; `git:` usa un
  commit fijo.
- **ADR:** registro de una decisión de arquitectura, con su contexto y sus alternativas.

Documentos de referencia en el repositorio del backend: `docs/adr/001-session-credential.md`
y `docs/adr/015-imagenes-del-catalogo.md`.

## 14. Historial de verificación

- **27 de noviembre de 2026 (agente, autorizado por Franklin).** Primero se observó
  la pérdida del código en la prueba HTTP (valor nulo frente a `UnfinishedInvoices`).
  Después, `flutter test --no-pub` dio 28 pruebas aprobadas, 13 de ellas HTTP, y
  `flutter analyze --no-pub` no encontró incidencias. Se comprobaron errores
  anteriores, JSON inválido, listas mal formadas, filtrado de campos,
  inmutabilidad, 401 con limpieza de sesión, fallo de red sin limpieza y respuestas
  vacías. Admin consume la lista para revisar bloqueos. Standard requiere verificar
  su compilación con esta revisión. La prueba de cierre con datos reales en Android
  queda pendiente.
- **29 de noviembre de 2026 (agente, revisión de este README).** `flutter pub get`
  no modificó archivos rastreados. `flutter analyze --no-pub`: `No issues found!`.
  `flutter test --no-pub`: `All tests passed!` con 28 pruebas.
