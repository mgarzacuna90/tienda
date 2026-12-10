# Tienda — 02 Base de datos

*Verificado con un volcado real de la estructura de Supabase (noviembre de 2026) y actualizado después de crear la tabla `destinatarios_lista`, de revocar permisos a `anon` y de aplicar los permisos por rol. Si la base cambia, la base manda. El volcado no incluyó datos de clientes, ventas ni valores de secretos. El 26 de noviembre de 2026 se añadieron 3 columnas de dinero a `ajustes` (cambio 5 de la sección 1). Ese mismo día, la Entrega 1 añadió la columna `invertido_desde` y 2 funciones (cambio 6). El 28 de noviembre de 2026, la Entrega 2 añadió las tablas `lotes` y `venta_lotes` y cambió o creó 6 funciones (cambio 7).*

## 1. Resumen

Proyecto de Supabase en plan gratuito: Postgres, Auth y Storage. La base real **coincide con el código del repositorio**: toda columna que el sitio lee o escribe existe, y las funciones que llama tienen los mismos nombres y parámetros. **No hay triggers.** Las **12 tablas** tienen RLS activado.

**Cambios posteriores al volcado (noviembre de 2026).** Ninguno se verificó con un volcado completo nuevo:

1. Se creó la tabla `destinatarios_lista` (sección 2) con una política propia solo para el dueño. Se verificó con pruebas de lectura (0 filas para un correo ajeno, filas para el dueño) y con el uso real de la app.
2. Se revocó el permiso de ejecución a `anon` y a `PUBLIC` en las 8 funciones de negocio. Se verificó con la Consulta E (sección 12) y con pruebas en la app.
3. Se revocó a `anon` el permiso sobre las tablas y secuencias de `public` (sección 7). Se verificó con la Consulta F y con el uso real (catálogo y ventas).
4. **Permisos por rol:** se creó la función `es_dueno()`, `registrar_venta` y `eliminar_venta` pasaron a `SECURITY DEFINER`, y se reemplazaron las políticas «acceso autenticados» por políticas de lectura abierta y escritura solo para el dueño, tanto en las tablas como en las fotos (sección 7). Se probó primero en un proyecto de prueba con 7 pruebas y luego se aplicó en el real; se verificó con la lista de políticas (Consulta G), con la Consulta E y con el uso real de la app como vendedor y como dueño.
5. **Dinero a mano (26 de noviembre de 2026):** se añadieron a `ajustes` las columnas `dinero_cuenta`, `dinero_efectivo` y `dinero_invertido` (numéricas, no nulas, con 0 por defecto) con `alter table … add column if not exists` (documento 03, Parte 9). El usuario las creó en el proyecto real y confirmó que la app guarda y muestra el dinero. No cambia permisos ni políticas: `ajustes` sigue siendo solo del dueño. No se verificó con un volcado completo nuevo.
6. **Entrega 1 (26 de noviembre de 2026):** se añadió a `ajustes` la columna `invertido_desde` (`timestamptz`, no nula, por defecto `now()`: la fecha en que se ejecutó el SQL) y se crearon las funciones `invertido_total()` y `compras_por_cliente(p_inicio, p_fin)`, ambas **solo para el dueño** (exigen `es_dueno()` y lanzan error si no). Con esto el dinero invertido se calcula y la columna `dinero_invertido` quedó sin uso. Se ejecutó en el proyecto real y el usuario confirmó que la app funciona. No cambia permisos ni políticas de tablas, ni funciones existentes. No se verificó con un volcado completo nuevo.
7. **Entrega 2 (28 de noviembre de 2026): caducidad por lotes.** Se crearon las tablas `lotes` y `venta_lotes` (solo dueño, con RLS), se pasó a lotes la única fecha que ya existía (1 lote), y se cambiaron `registrar_venta` y `eliminar_venta` (las funciones con las que vende el vendedor, ambas siguen `SECURITY DEFINER`) y `registrar_compra`. Se crearon `agregar_lote`, `retirar_lote` y `fijar_inventario`, solo para el dueño. Antes de esto, el proyecto real tuvo una versión intermedia con **una sola fecha por producto** (columna `productos.caduca` y función `retirar_vencidos`): se reemplazó por los lotes. La columna `productos.caduca` queda **sin uso** (se conserva: borrar columnas es irreversible) y `retirar_vencidos` queda sin uso (el Bloque C del documento 03, Parte 11, la quita; no sé si ya se ejecutó). Al correr el Bloque A en el real dio el error 42P07 porque las tablas ya existían (de un intento anterior); se comprobó con consultas de solo lectura que tenían la estructura, las políticas y los permisos correctos, que las 6 funciones usan lotes y que la migración corrió una sola vez. El usuario confirmó «todo funciona bien» tras las pruebas. No se verificó con un volcado completo nuevo.

## 2. Tablas (12)

Todos los `id` son `bigint generated always as identity`, salvo `ajustes` (fila única).

| Tabla | Columnas | Notas |
| --- | --- | --- |
| `clientes` | id, nombre (obligatorio), telefono, created\_at | El teléfono se guarda como 10 dígitos sin formato (la app lo normaliza) |
| `productos` | id, nombre, precio (numeric, 0), cantidad (integer, 0), minimo (integer, 0), posicion (integer, 1 a 9), imagen\_url, created\_at, caduca (date, **sin uso** desde la Entrega 2) | `cantidad` **puede ser negativa**. `posicion` es única entre los productos que la tienen |
| `ventas` | id, created\_at, total (numeric, 0), cliente\_id, a\_credito (boolean, false), es\_saldo\_anterior (boolean, false), usuario\_email | `usuario_email` lo pone la función `registrar_venta` desde el token de sesión |
| `venta_items` | id, venta\_id, producto\_id, nombre, precio, cantidad (mayor a 0) | Guarda nombre y precio al momento de vender |
| `abonos` | id, cliente\_id (obligatorio), monto (mayor a 0), created\_at |  |
| `ajustes` | id (fila única: id = 1), banco, titular, cuenta, nota, **dinero\_cuenta**, **dinero\_efectivo**, **dinero\_invertido** (numeric, 0, sin uso), **invertido\_desde** (timestamptz, fecha de la migración) | Datos de pago que aparecen en el mensaje de WhatsApp (`cuenta` es el número de cuenta del banco) y, desde noviembre de 2026, el dinero en cuenta y en efectivo que el dueño escribe a mano (Historial → Configuración) y `invertido_desde`, la fecha desde la que se cuenta el dinero invertido. `dinero_invertido` quedó **sin uso** desde la Entrega 1 (se conserva: borrar columnas es irreversible). **Solo el dueño la lee** |
| `duenos` | email | Correos con rol de dueño (en minúsculas) |
| `compras` | id, created\_at, costo (numeric, 0 o más), pagada (boolean, false), pagada\_el, usuario\_email | **Solo el dueño la lee** |
| `compra_items` | id, compra\_id, producto\_id, nombre, cantidad (mayor a 0) | **Solo el dueño la lee** |
| `destinatarios_lista` | id, nombre (obligatorio), telefono (obligatorio, exactamente 10 dígitos), activo (boolean, true), orden (integer, 0) | Personas a las que el dueño puede enviar la lista de compras por WhatsApp. Contiene datos personales: **solo el dueño puede leerla** (ver sección 7). No se anotan sus valores en los documentos |
| `lotes` | id, producto\_id (obligatorio), caduca (date, obligatoria), cantidad (integer, 0 o más), created\_at | Un lote es una compra (o piezas ya existentes) con su fecha de caducidad. Los lotes con cantidad 0 **no se borran**. **Solo el dueño la lee** |
| `venta_lotes` | id, venta\_item\_id (obligatorio), lote\_id, caduca (date), cantidad (mayor a 0) | De qué lote salieron las piezas de cada renglón de venta, para devolverlas a los mismos lotes si se elimina la venta. **Solo el dueño la lee**; la llena `registrar_venta` |

## 3. Relaciones

| Desde | Hacia | Al borrar el padre |
| --- | --- | --- |
| `ventas.cliente_id` | `clientes` | **Queda sin cliente** (la venta se conserva) |
| `venta_items.venta_id` | `ventas` | Se borran los renglones |
| `venta_items.producto_id` | `productos` | El renglón queda sin producto |
| `abonos.cliente_id` | `clientes` | **Se borran sus abonos** |
| `compra_items.compra_id` | `compras` | Se borran los renglones |
| `compra_items.producto_id` | `productos` | El renglón queda sin producto |
| `lotes.producto_id` | `productos` | **Se borran sus lotes** |
| `venta_lotes.venta_item_id` | `venta_items` | Se borran los renglones |
| `venta_lotes.lote_id` | `lotes` | Queda sin lote (conserva la fecha) |

`destinatarios_lista` no tiene relaciones con otras tablas.

## 4. Reglas de negocio guardadas en la base

- **Deuda de un cliente** = suma de sus ventas a crédito (incluye saldos anteriores) menos la suma de sus abonos. No se guarda como número: la calcula la vista `saldo_clientes`.
- **Saldo anterior:** una venta a crédito con `es_saldo_anterior = true`, sin renglones, que representa una deuda traída de otra aplicación. No cuenta como venta en `resumen_periodo`. Se creaba con `fijar_deudas_anteriores` (hoy no hay pantalla que la use).
- **Inventario:** `registrar_venta` resta sin validar existencias; `registrar_compra` suma. Las ventas nunca se bloquean.
- **Lugares 1 a 9:** `asignar_lugar` intercambia con el producto que ya tenía ese lugar.
- **Estado de cuenta:** muestra solo lo posterior al último momento en que el saldo llegó a cero. Esa lógica existe en JavaScript (`cuenta.js`) y en SQL (`texto_respaldo`, `reiniciar_historial`).
- **Destinatarios de la lista de compras:** la app toma solo las filas con `activo = true`, ordenadas por `orden`. El teléfono debe tener exactamente 10 dígitos (regla `destinatarios_lista_telefono_check`). Para agregar, cambiar o quitar un destinatario se usa Supabase (Table Editor o SQL Editor); la app no tiene pantalla para eso.
- **Dinero a mano:** `dinero_cuenta` y `dinero_efectivo` son cifras que escribe el dueño; la base no las calcula ni las cambia con ventas, abonos o compras. La app guarda con `upsert` de esas 2 columnas (no toca `banco`, `titular`, `cuenta`, `nota` ni `dinero_invertido`) y las muestra en el resumen del Historial solo al dueño.
- **Dinero invertido (calculado):** `invertido_total()` suma `compras.costo` de las recompras con `pagada = true` y `pagada_el` mayor o igual a `ajustes.invertido_desde`. Una recompra sin pagar no suma hasta que se marca pagada; lo anterior a esa fecha no cuenta. «Gastos» no usa esta función: lista todas las recompras (también las sin pagar), así que ambas cifras pueden diferir.
- **Compras por cliente:** `compras_por_cliente` agrupa por cliente las ventas con `a_credito`, sin `es_saldo_anterior`, dentro del rango recibido. Una venta de contado no guarda cliente (`registrar_venta` solo manda `p_cliente_id` si es a crédito), así que no aparece.
- **Lotes (Entrega 2):** cada compra con fecha crea un lote (`registrar_compra`, solo si el renglón trae `caduca`; sin fecha solo suma el inventario). El inventario del producto sigue siendo el total; las **piezas sin fecha** son `cantidad` menos la suma de sus lotes. `registrar_venta` descuenta primero del lote que vence antes (`caduca`, luego `id`) y lo anota en `venta_lotes`; si se vende más de lo que hay en lotes, el resto solo baja el inventario (puede quedar negativo, como siempre). `eliminar_venta` devuelve las piezas a los mismos lotes. `fijar_inventario(producto, cantidad)` cambia el inventario a mano: si baja, descuenta primero de los lotes que vencen antes (sin anotarlo en `venta_lotes`); si sube, las piezas nuevas quedan sin fecha. `agregar_lote(producto, fecha, cantidad, sumar)` crea un lote; sin cantidad toma las piezas sin fecha; con `sumar = true` suma esa cantidad al inventario (llegó mercancía). `retirar_lote(lote)` descuenta del inventario las piezas del lote y lo deja en 0. «Por caducar» lista los lotes con piezas que vencen en 7 días o menos, y los vencidos.
- **Eliminar ventas (vendedor):** `eliminar_venta` solo deja al vendedor borrar «su última venta» (la más reciente con su correo). Por construcción, al borrarla la anterior pasa a ser la última, así que puede borrar sus ventas una tras otra, de la más reciente a la más antigua. Deducido de la función; no se probó.

## 5. Índices

- Llaves primarias `<tabla>_pkey`.
- `productos_posicion_unico`: índice único sobre `posicion` donde `posicion` no es nula.
- `lotes_producto_caduca_idx` (producto, fecha), `lotes_caduca_idx` (fecha, solo donde hay piezas) y `venta_lotes_item_idx` (renglón de venta).

## 6. Vista

`saldo_clientes` (con `security_invoker=true`, o sea, respeta los permisos de quien consulta): columnas `id`, `nombre`, `telefono`, `saldo`.

## 7. Seguridad: RLS y políticas

### Función ayudante

`es_dueno()` devuelve `true` si el correo de la sesión (en minúsculas) está en `duenos`. Es `STABLE`, `SECURITY DEFINER`, con `search_path = public`. `anon` no puede ejecutarla; `authenticated` y `service_role` sí.

### Políticas (desde noviembre de 2026)

| Esquema | Tabla | Política | Comando | Roles | Condición |
| --- | --- | --- | --- | --- | --- |
| public | `productos`, `clientes`, `ventas`, `venta_items`, `abonos` (5) | leer autenticados | SELECT | authenticated | `true` |
| public | `productos`, `clientes`, `ventas`, `venta_items`, `abonos` (5) | escribir solo dueño | todos | authenticated | `es_dueno()` (en `using` y en `with check`) |
| public | `ajustes`, `compras`, `compra_items` (3) | solo dueño | todos | authenticated | `es_dueno()` (lectura y escritura) |
| public | `duenos` | ver duenos | SELECT | authenticated | `true` |
| public | `destinatarios_lista` | solo dueño | todos | authenticated | existe en `duenos` el correo de la sesión (en `using` y en `with check`) |
| public | `lotes`, `venta_lotes` (2) | solo dueño | todos | authenticated | `es_dueno()` (en `using` y en `with check`) |
| storage | `objects` | fotos productos ver | SELECT | authenticated | solo el bucket `productos` |
| storage | `objects` | fotos productos subir / cambiar / borrar (3) | INSERT / UPDATE / DELETE | authenticated | bucket `productos` y `es_dueno()` |

La política «escribir solo dueño» es `FOR ALL`, así que también cubre SELECT para el dueño; para los demás, la política «leer autenticados» sigue dando solo lectura.

**Consecuencias:**

- **Vendedor:** puede leer `productos`, `clientes`, `ventas`, `venta_items` y `abonos` (y la vista `saldo_clientes`), y escribir **solo** con `registrar_venta` y `eliminar_venta`. Escribir directo en cualquier tabla, leer `ajustes`, `compras`, `compra_items` y `destinatarios_lista`, y subir, cambiar o borrar fotos le da error o 0 filas, aunque use la API.
- **Dueño:** puede todo, siempre que su correo esté en `duenos` en minúsculas.
- Sin sesión (`anon`) no se puede leer ni escribir ninguna tabla.
- **Lotes:** el vendedor no lee `lotes` ni `venta_lotes` ni llama a `agregar_lote`, `retirar_lote` o `fijar_inventario` (dan error). Aun así, sus ventas descuentan de los lotes, porque `registrar_venta` y `eliminar_venta` son `SECURITY DEFINER`.
- El registro abierto de usuarios está **desactivado** (confirmado por el usuario). Hoy existen únicamente las cuentas creadas a mano: el dueño y un vendedor.
- **Dato personal que el vendedor sí lee:** los teléfonos de los clientes están en `clientes`. El usuario lo aceptó (noviembre de 2026).
- Las funciones `registrar_compra`, `asignar_lugar`, `sumar_inventario`, `fijar_deudas_anteriores` y `reiniciar_historial` se ejecutan con los permisos de quien las llama (no son `SECURITY DEFINER`), por lo que un vendedor que las llame no puede escribir con ellas.

**Permisos de ejecución de funciones:** desde noviembre de 2026, las 8 funciones de negocio (`registrar_venta`, `eliminar_venta`, `sumar_inventario`, `asignar_lugar`, `resumen_periodo`, `reiniciar_historial`, `fijar_deudas_anteriores`, `registrar_compra`) y `es_dueno` solo tienen EXECUTE para `authenticated` y `service_role`; se revocó a `anon` y a `PUBLIC`. `catalogo()` conserva EXECUTE para `anon` y `authenticated` a propósito (catálogo público). `texto_respaldo` y `enviar_respaldo` **no** tienen permiso para público, `anon` ni `authenticated` (solo las ejecuta la tarea programada). Son `SECURITY DEFINER`: `catalogo`, `es_dueno`, `registrar_venta` y `eliminar_venta`; las demás se ejecutan con los permisos de quien las llama. `invertido_total` y `compras_por_cliente` (26 de noviembre de 2026) también solo tienen EXECUTE para `authenticated` y `service_role`, y por dentro exigen `es_dueno()`. `agregar_lote`, `retirar_lote` y `fijar_inventario` (28 de noviembre de 2026) igual: solo `authenticated` y `service_role`, con `es_dueno()` por dentro y sin `SECURITY DEFINER`. Una función nueva creada en Supabase puede quedar abierta a `anon` por defecto: repetir la revocación para ella.

**Permisos de tablas para `anon` (noviembre de 2026):** el proyecto real, al ser antiguo, había heredado de Supabase permiso de lectura para `anon` sobre las 10 tablas y la vista. Se comprobó que `anon` veía 0 filas (por RLS), así que no había fuga, pero la protección dependía solo de RLS. Se revocó con `revoke all on all tables in schema public from anon` y lo mismo para las secuencias. Se verificó con la Consulta F (`anon_lee = false` en las 11 filas, `autenticado_lee = true`) y el usuario confirmó que el catálogo público y las ventas siguen funcionando. **Una tabla nueva creada en este proyecto puede volver a heredar el permiso para `anon`:** repetir el `revoke` y activar su RLS. Un proyecto nuevo creado con el documento 03 no tiene este problema, pero sí necesita la Parte 2b para dar permisos a `authenticated`.

**Tablas nuevas y permisos por rol:** al crear una tabla nueva, activar su RLS y escribir sus políticas con `es_dueno()` según quién deba leer y escribir. Si el vendedor necesita escribir en ella, hacerlo con una función `SECURITY DEFINER` que valide, no con permiso directo.

## 8. Funciones (17)

| Función | Parámetros | Devuelve | Qué hace | La llama |
| --- | --- | --- | --- | --- |
| `registrar_venta` | items jsonb, p\_cliente\_id bigint (null), p\_a\_credito boolean (false) | bigint | Crea la venta, bloquea y descuenta cada producto, guarda renglones y total, y descuenta primero del lote que vence antes (lo anota en `venta_lotes`). Crédito exige cliente. Guarda el correo de quien vende. **`SECURITY DEFINER`**, `search_path = public` | `ventas.js` |
| `eliminar_venta` | p\_venta\_id bigint | void | Si quien llama **no es dueño**, solo puede borrar su última venta. Devuelve al inventario los productos de la venta y a los mismos lotes lo que se les había descontado, y la borra. **`SECURITY DEFINER`**, `search_path = public` | `historial.js` |
| `es_dueno` | ninguno | boolean | ¿El correo de la sesión está en `duenos`? La usan las políticas de RLS. **`SECURITY DEFINER`**, `search_path = public` | Las políticas |
| `sumar_inventario` | items jsonb | void | Suma cantidades al inventario. **Obsoleta** (la reemplazó `registrar_compra`) | Nadie |
| `asignar_lugar` | p\_producto\_id bigint, p\_lugar integer | void | Pone el producto en un lugar de 1 a 9 (o lo quita con null) e intercambia con quien lo tenía | `productos.js` |
| `resumen_periodo` | p\_inicio, p\_fin (timestamptz) | tabla: num\_ventas, total, contado, credito, abonos | Suma ventas y abonos del periodo, **sin contar saldos anteriores**. No valida rol | `historial.js` |
| `reiniciar_historial` | p\_conservar\_deudas boolean | void | **Solo dueño.** Con `true` conserva los movimientos pendientes de cada cliente; con `false` borra todas las ventas y abonos. No toca inventario | `historial.js` |
| `catalogo` | ninguno | tabla: id, nombre, precio, imagen\_url, posicion | Catálogo público. `SECURITY DEFINER`, `search_path = public`, ordenado por lugar y nombre | `catalogo.html` |
| `fijar_deudas_anteriores` | items jsonb | integer | **Solo dueño.** Crea, actualiza o borra el saldo anterior de cada cliente | Nadie (`deudas.js` ya no existe) |
| `registrar_compra` | items jsonb, p\_costo numeric, p\_pagada boolean | bigint | Crea la compra y sus renglones, suma el inventario y crea un lote por cada renglón que traiga `caduca` | `comprar.js` |
| `texto_respaldo` | ninguno | text | Arma el texto del correo: clientes con deuda y sus movimientos pendientes (zona America/Mexico\_City) | `enviar_respaldo` |
| `enviar_respaldo` | ninguno | bigint | Manda ese texto por Resend usando `pg_net` y los secretos de Vault | Tarea programada |
| `invertido_total` | ninguno | numeric | **Solo dueño.** Suma el costo de las recompras pagadas desde `ajustes.invertido_desde` | `resumen.js` |
| `compras_por_cliente` | p\_inicio, p\_fin (timestamptz) | tabla: id\_cliente, nombre\_cliente, num\_compras, total\_comprado | **Solo dueño.** Compras a crédito por cliente en el rango, de mayor a menor total, sin saldos anteriores | `porcliente.js` |
| `agregar_lote` | p\_producto\_id bigint, p\_caduca date, p\_cantidad integer (null), p\_sumar boolean (false) | void | **Solo dueño.** Crea un lote; sin cantidad toma las piezas sin fecha; con `p_sumar` suma al inventario | `productos.js` |
| `retirar_lote` | p\_lote\_id bigint | void | **Solo dueño.** Descuenta del inventario las piezas del lote y lo deja en 0 | `caducidad.js` |
| `fijar_inventario` | p\_producto\_id bigint, p\_cantidad integer | void | **Solo dueño.** Cambia el inventario a mano; si baja, descuenta primero de los lotes que vencen antes | `productos.js` |
| `retirar_vencidos` | p\_producto\_id bigint, p\_cantidad integer | void | **Obsoleta** (versión intermedia de una sola fecha por producto). Nadie la llama; puede existir hasta correr el Bloque C | Nadie |

**Verificación de las 17 funciones:** el volcado real de noviembre de 2026 contenía **11** funciones, todas excepto `es_dueno`. `es_dueno` se añadió después del volcado, por lo que **debe verificarse con las Consultas E y G** (sección 12): la Consulta E debe listarla con `anon_puede = false`, `autenticado_puede = true` y `security_definer = true`; la Consulta G debe mostrar las políticas de las tablas que dependen de ella (si `es_dueno` no existiera, esas políticas no se habrían podido crear). La Consulta A también muestra su definición completa. Hasta que se haga un volcado completo nuevo, las 17 funciones (más `retirar_vencidos`, si sigue existiendo) son lo documentado, no lo volcado. `registrar_venta`, `eliminar_venta`, `registrar_compra`, `agregar_lote`, `retirar_lote` y `fijar_inventario` se comprobaron el 28 de noviembre de 2026 con una consulta de solo lectura que muestra que su definición menciona los lotes (Consulta I). `invertido_total` y `compras_por_cliente` se añadieron el 26 de noviembre de 2026: comprobar con la Consulta E que tengan `anon_puede = false`, `autenticado_puede = true` y `security_definer = false`.

El código fuente completo está en el documento 03. La tabla `destinatarios_lista` no usa funciones: `comprar.js` la consulta directamente.

**Nota de formato:** las funciones guardadas antes de noviembre de 2026 tienen sangrías acumuladas por haberse pegado desde el editor del celular (por ejemplo, `texto_respaldo` ocupa unos 19 KB). Se comprobó que las 11 originales eran **idénticas, ignorando espacios**, a las versiones limpias del documento 03. Después se añadió `es_dueno` y se cambió el modo de ejecución de `registrar_venta` y `eliminar_venta`. Volver a crear las funciones con formato limpio es opcional.

## 9. Almacenamiento

Bucket `productos`, **público** (cualquiera con la dirección ve la foto). Los archivos se llaman `marca-de-tiempo-aleatorio.jpg` y su dirección se guarda en `productos.imagen_url`. Las 4 políticas de `storage.objects`: ver, para cualquier usuario con sesión; subir, cambiar y borrar, solo para el dueño.

## 10. Correo semanal de respaldo

- **Tarea programada** `respaldo-miercoles`: horario `0 14 * * 3` (miércoles 14:00 UTC, 8:00 am en Ciudad de México), **activa**, comando `select enviar_respaldo()`.
- **Secretos en Vault** (solo se verificaron los nombres): `resend_api_key` y `correo_respaldo`.
- **Extensiones instaladas:** pg\_cron, pg\_net, supabase\_vault, pg\_stat\_statements, pgcrypto, plpgsql, uuid-ossp.
- **Resend:** el remitente de pruebas `onboarding@resend.dev` solo puede enviar al correo con el que se registró la cuenta de Resend.
- El mensaje contiene nombres y montos de clientes que deben dinero.
- **Verificado el 25 de noviembre de 2026:** `cron.job_run_details` mostró 4 ejecuciones, la última el 18 de noviembre con `succeeded`, y el usuario confirmó que el correo llegó.

## 11. Autenticación y administración de usuarios

- Supabase Auth con correo y contraseña. Los usuarios se crean a mano en el panel (Authentication → Users → Add user, con Auto Confirm).
- **Dueño** = correo presente en `duenos`. Cualquier otro correo es vendedor. Para agregar otro dueño: insertar su correo en minúsculas en `duenos`. Ese correo también pasa a poder escribir en las tablas y leer `ajustes`, `compras`, `compra_items` y `destinatarios_lista`.
- Registro abierto desactivado (Authentication → Sign In / Providers → Allow new users to sign up).

## 12. Consultas de solo lectura para volver a verificar la base

Pegar cada una en una hoja nueva del SQL Editor, tocar Run y exportar el resultado (Export → Download CSV). No devuelven datos de clientes ni valores de secretos. El SQL Editor solo muestra el resultado de la última consulta de la hoja. **Antes de cada una, revisar el nombre del proyecto arriba.**

**Consulta A: estructura completa**

```sql
select jsonb_pretty(jsonb_build_object(
  'columnas', (
    select jsonb_agg(jsonb_build_object(
      'tabla', table_name, 'columna', column_name, 'tipo', data_type,
      'nulo', is_nullable, 'defecto', column_default
    ) order by table_name, ordinal_position)
    from information_schema.columns where table_schema = 'public'
  ),
  'reglas', (
    select jsonb_agg(jsonb_build_object(
      'tabla', conrelid::regclass::text, 'nombre', conname,
      'regla', pg_get_constraintdef(oid)
    ) order by conrelid::regclass::text, conname)
    from pg_constraint where connamespace = 'public'::regnamespace
  ),
  'rls_activado', (
    select jsonb_agg(jsonb_build_object('tabla', relname, 'rls', relrowsecurity) order by relname)
    from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r'
  ),
  'politicas', (
    select jsonb_agg(jsonb_build_object(
      'esquema', schemaname, 'tabla', tablename, 'politica', policyname,
      'roles', roles, 'comando', cmd, 'using', qual, 'check', with_check
    ) order by tablename, policyname)
    from pg_policies where schemaname in ('public', 'storage')
  ),
  'funciones', (
    select jsonb_agg(jsonb_build_object(
      'nombre', p.proname, 'argumentos', pg_get_function_arguments(p.oid),
      'security_definer', p.prosecdef, 'definicion', pg_get_functiondef(p.oid)
    ) order by p.proname)
    from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
  ),
  'permisos_funciones', (
    select jsonb_agg(jsonb_build_object('funcion', routine_name, 'quien', grantee) order by routine_name, grantee)
    from information_schema.routine_privileges
    where routine_schema = 'public' and grantee in ('anon', 'authenticated', 'public')
  ),
  'vistas', (
    select jsonb_agg(jsonb_build_object('vista', viewname, 'definicion', definition))
    from pg_views where schemaname = 'public'
  ),
  'triggers', (
    select jsonb_agg(jsonb_build_object('trigger', tgname, 'tabla', tgrelid::regclass::text))
    from pg_trigger
    where not tgisinternal
      and tgrelid in (select oid from pg_class where relnamespace = 'public'::regnamespace)
  ),
  'extensiones', (select jsonb_agg(extname order by extname) from pg_extension),
  'buckets', (select jsonb_agg(jsonb_build_object('id', id, 'publico', public)) from storage.buckets)
)) as estructura;
```

**Consulta B: índices, identidad, opciones de vistas, tarea programada y nombres de secretos**

```sql
select
  (select jsonb_agg(jsonb_build_object('tabla', tablename, 'indice', indexname, 'definicion', indexdef))
   from pg_indexes where schemaname = 'public') as indices,
  (select jsonb_agg(jsonb_build_object('tabla', c.relname, 'columna', a.attname, 'identidad', a.attidentity))
   from pg_attribute a join pg_class c on c.oid = a.attrelid
   where c.relnamespace = 'public'::regnamespace and a.attidentity <> '') as identidad,
  (select jsonb_agg(jsonb_build_object('vista', c.relname, 'opciones', c.reloptions))
   from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'v') as opciones_vistas,
  (select jsonb_agg(jsonb_build_object('tarea', jobname, 'horario', schedule, 'activa', active, 'comando', command))
   from cron.job) as tareas_programadas,
  (select jsonb_agg(name) from vault.secrets) as nombres_de_secretos;
```

**Consulta C: destinatarios cargados, sin mostrar los teléfonos**

```sql
select id, nombre, orden, activo, length(telefono) as digitos
from destinatarios_lista order by orden;
```

**Consulta D: probar que la protección funciona (no guarda nada)**

Cada `select` va en su propia hoja, porque el editor solo muestra el último resultado. Esta es la prueba del correo ajeno; debe dar 0. Para probar al dueño, cambiar el correo por el del dueño (en minúsculas, solo en la pantalla, sin pegarlo en el chat); debe dar el número de destinatarios.

```sql
begin;
set local role authenticated;
select set_config('request.jwt.claims', '{"email":"nadie@ejemplo.com"}', true);
select count(*) as visto_por_un_extrano from destinatarios_lista;
rollback;
```

Si la tabla está vacía, un 0 no prueba nada por sí solo. En un proyecto de prueba, insertar antes un destinatario ficticio dentro del mismo `begin … rollback` (por ejemplo `insert into destinatarios_lista (nombre, telefono, orden) values ('Prueba', '0000000000', 1);`): el extraño debe ver 0 y el dueño 1.

**Consulta E: permisos de ejecución de las funciones (solo lectura)**

Debe dar `anon_puede = false` en todas las funciones menos `catalogo`, y `security_definer = true` solo en `catalogo`, `es_dueno`, `registrar_venta` y `eliminar_venta`. Las dos del respaldo dan `false` en `anon_puede` y en `autenticado_puede`.

```sql
select
  p.proname as funcion,
  has_function_privilege('anon', p.oid, 'execute') as anon_puede,
  has_function_privilege('authenticated', p.oid, 'execute') as autenticado_puede,
  p.prosecdef as security_definer
from pg_proc p
where p.pronamespace = 'public'::regnamespace
  and p.prokind = 'f'
order by p.proname;
```

**Consulta F: permisos de las tablas y la vista (solo lectura)**

Debe dar `autenticado_lee = true` y `anon_lee = false` en las 13 filas (12 tablas y la vista `saldo_clientes`). Si `anon_lee` sale `true` en alguna, comprobar con `set local role anon` (dentro de `begin … rollback`) cuántas filas ve; debe ser 0. Si sale `true`, repetir el `revoke` de la sección 7.

```sql
select
  c.relname as tabla,
  has_table_privilege('authenticated', c.oid, 'select') as autenticado_lee,
  has_table_privilege('anon', c.oid, 'select') as anon_lee
from pg_class c
where c.relnamespace = 'public'::regnamespace
  and c.relkind in ('r', 'v')
order by c.relname;
```

**Consulta G: políticas de las tablas (solo lectura)**

Debe mostrar, en las 10 tablas de negocio, las políticas de la sección 7 y **ninguna** llamada «acceso autenticados». Resultado esperado: `productos`, `clientes`, `ventas`, `venta_items` y `abonos` con «escribir solo dueño» (ALL) y «leer autenticados» (SELECT); `ajustes`, `compras` y `compra_items` con «solo dueño» (ALL); `destinatarios_lista`, `lotes` y `venta_lotes` con «solo dueño» (ALL); `duenos` con «ver duenos» (SELECT).

```sql
select tablename, policyname, cmd
from pg_policies
where schemaname = 'public'
order by tablename, policyname;
```

**Consulta H: columnas de dinero de `ajustes` (solo lectura)**

Debe dar 4 filas: `dinero_cuenta`, `dinero_efectivo`, `dinero_invertido` e `invertido_desde`.

```sql
select column_name, data_type, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'ajustes'
  and (column_name like 'dinero%' or column_name = 'invertido_desde')
order by column_name;
```

**Consulta I: lotes y funciones de la caducidad (solo lectura)**

Cada una en su propia hoja. La primera debe mostrar `lotes` con `id`, `producto_id`, `caduca`, `cantidad` y `created_at`, y `venta_lotes` con `id`, `venta_item_id`, `lote_id`, `caduca` y `cantidad`:

```sql
select table_name, column_name, data_type
from information_schema.columns
where table_schema = 'public' and table_name in ('lotes', 'venta_lotes')
order by table_name, ordinal_position;
```

La segunda debe dar las 6 funciones con `usa_lotes = true`:

```sql
select proname,
       position('lotes' in pg_get_functiondef(oid)) > 0 as usa_lotes
from pg_proc
where pronamespace = 'public'::regnamespace
  and proname in ('registrar_venta','eliminar_venta','registrar_compra',
                  'agregar_lote','retirar_lote','fijar_inventario')
order by proname;
```

La tercera debe dar `rls = true`, `autenticado_lee = true` y `anon_lee = false` en las dos tablas:

```sql
select c.relname as tabla, c.relrowsecurity as rls,
  has_table_privilege('authenticated', c.oid, 'select') as autenticado_lee,
  has_table_privilege('anon', c.oid, 'select') as anon_lee
from pg_class c
where c.relnamespace = 'public'::regnamespace
  and c.relname in ('lotes', 'venta_lotes');
```

## 13. Lo que no se pudo verificar

- Los datos mismos (clientes, ventas, abonos): no se leyeron a propósito.
- La configuración de Auth distinta del registro abierto (por ejemplo, confirmación de correo).
- Archivos huérfanos en Storage.
- Que la tabla `destinatarios_lista`, la función `es_dueno` y las políticas por rol aparezcan como se documentan en un volcado completo nuevo de la estructura (se comprobó con las Consultas E, F y G, con pruebas en un proyecto de prueba y con el uso real).
- Que un vendedor reciba error al subir, cambiar o borrar fotos directamente con la API (las políticas existen y la prueba con SQL de las tablas dio lo esperado; las fotos no se probaron una por una).
- El borrado en cadena de ventas por un vendedor (sección 4): deducido de la función, no probado.
- Que las 3 columnas de dinero y `invertido_desde` de `ajustes` aparezcan en un volcado completo nuevo (se comprobó con el uso real de la app; la Consulta H sirve para volver a verificarlo).
- Entrega 2: el usuario confirmó «todo funciona bien» tras correr el SQL y las 16 pruebas del documento 03 (Parte 11), sin detallar punto por punto. No se verificó con un volcado completo nuevo que `lotes`, `venta_lotes` y las 6 funciones aparezcan como se documentan (se comprobó con la Consulta I y con las pruebas). No sé si ya se ejecutó el Bloque C (quitar `retirar_vencidos`).
- `invertido_total` y `compras_por_cliente`: el usuario confirmó que la app funciona con ellas; no sé si corrió las pruebas SQL de lectura (`Pruebas_SQL_entrega1.md`, que están en el documento 03, Parte 10). Verificarlas con la Consulta E.
