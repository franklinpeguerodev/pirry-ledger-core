# pirry_ledger_core

Paquete Dart compartido por las dos apps de Pirry Ledger (`pirry-ledger-admin`
y `pirry-ledger-standard`): cliente HTTP, almacenamiento seguro del token de
sesion, autenticacion y la cache local de las fotos del catalogo.

## Modulos

- `lib/config/env.dart`: la URL de la API. Nunca esta hardcodeada, se pasa con
  `--dart-define=API_BASE_URL=...`.
- `lib/core/http`: `ApiClient` (JSON, multipart y descarga) y `ApiException`,
  que nunca expone detalles internos.
- `lib/core/storage`: `SecureTokenStorage`, el token de la sesion en
  almacenamiento cifrado.
- `lib/features/auth`: login, logout, cambio de contrasena y cambio de rol.
- `lib/features/media`: la cache de las fotos del catalogo (ADR 015).

## Fotos del catalogo (ADR 015)

El backend es la unica fuente de la verdad. El cliente **no** decide que foto
hay ni cual falta:

- El cliente guarda la `revision` que le dio el servidor y la manda como
  cursor. El servidor responde con lo que cambio desde esa revision.
- Las fotos se descargan de una URL firmada, **sin** la cabecera
  `Authorization`: la firma de la URL es la credencial y mandarle el token de
  la sesion a un tercero lo expone.
- Lo descargado se comprueba contra el `sha256` que da el servidor. Si no
  coincide, la foto se rechaza.
- Las bajas se aplican antes que las altas.
- Si el servidor rechaza el cursor (`400`) o una firma caduca (`403`), el
  cliente tira su cache y pide la sincronizacion completa otra vez.
- Las fotos quedan en el directorio de soporte de la app, que Android no
  borra solo.

## Comandos

### Sesion y sucursal

El contrato de `GET /me` se contrasto con el backend en la revision `1fa48d2`.
`MeResponse` y `AuthState` incluyen `branchId`, recibido al iniciar sesion y al
restaurarla. El campo es opcional para admitir consumidores y respuestas
anteriores. Al cerrar sesion se limpia junto con el usuario.

Si falla la restauracion por red o por indisponibilidad del servidor, el token
se conserva y el estado expone el error. La app puede reintentar llamando a
`AuthController.init()`. La sesion solo se considera autenticada cuando `/me`
responde correctamente. Un `401` descarta el token. La interfaz de reintento
corresponde a cada app consumidora.

Las pruebas de autenticacion usan respuestas simuladas para verificar estos
flujos y el cambio de sucursal entre cuentas. Las apps consumidoras requieren
su propia verificacion con la misma revision del core.

### Verificacion

```powershell
flutter analyze
flutter test
```
