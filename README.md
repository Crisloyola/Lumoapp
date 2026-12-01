# Lumo (app Android)

Ventas, inventario y fiados, funcionando sin internet. Flutter + drift (SQLite local) + Riverpod + go_router.
Con Supabase: cuenta con correo y contraseña (registro, ingreso, olvidé mi contraseña) y
respaldo/sincronización entre celulares. Sin claves de Supabase la app funciona solo en el celular, sin login.
Al cerrar sesión se borran los datos del celular (quedan en la nube).

- ID de la app: `pe.nexusdv.lumo`
- Web y páginas legales: proyecto `cuadra-landing`

## Supabase (una sola vez)

1. En Supabase > SQL Editor ejecuta `supabase/app.sql` (tablas, RLS por usuario).
2. Authentication > Sign In / Providers: deja activado **Email**.
3. Authentication > URL Configuration > Redirect URLs: agrega `pe.nexusdv.lumo://login-callback`
   (enlaces de confirmar correo y cambiar contraseña).
4. Copia `env.example.json` como `env.json` y pon la URL y la publishable key
   (Project Settings > API Keys). `env.json` no se sube a git.

## Comandos

```bash
flutter run --dart-define-from-file=env.json   # con login y sincronización
flutter run                                    # solo local
flutter test                        # pruebas de ventas, stock y fiados
dart run build_runner build         # regenerar lib/data/db.g.dart tras cambiar tablas
flutter build appbundle --dart-define-from-file=env.json   # .aab para Google Play
```

## Estructura

```
lib/
  core/      tema (colores de la marca) y dinero en céntimos
  data/      base local (db.dart), repositorio y providers
  features/  home · sale (vender/cobrar) · products · credit (fiados)
  widgets/   piezas compartidas
```

Todo el dinero se guarda en céntimos (`int`). Cada tabla tiene id UUID, `updatedAt`,
`deletedAt` (borrado lógico) y `syncedAt` para la sincronización con Supabase.

## Sincronización (`lib/data/sync.dart`)

- Subir: toda fila con `syncedAt = null` se manda a Supabase y luego se marca.
- Bajar: se piden las filas con `server_updated_at` posterior a la última vez.
- Conflictos: gana el `updatedAt` más reciente, en el celular y en el servidor.
- Corre al iniciar sesión, al volver a la app, 5 s después de cada cambio y con el botón.

Límites conocidos (bien para un celular por negocio; revisar antes de multi-celular):
- El stock se guarda como número, no como movimientos: si dos celulares venden el mismo
  producto sin internet, al sincronizar queda el stock del último que cambió.
- El número de venta (#0128) es por celular; dos celulares pueden repetir números.
# Lumoapp
