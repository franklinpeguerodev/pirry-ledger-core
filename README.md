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

```powershell
flutter analyze
flutter test
```
