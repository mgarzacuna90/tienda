# Tienda — 05 Cambios de diciembre de 2026

*Estado al 13 de diciembre de 2026. **Si este documento contradice a los documentos 00 a 04, manda este** (y, sobre todos, el código y la base).*

## 1. Base de datos
- La tienda usa el proyecto de Supabase **compartido** con préstamos y Aportaciones (`jkbkqsklajbfrfwilvfa`).
- El proyecto anterior (`vyrpnkbvurbueugpuwak`) quedó **en pausa**, sin borrar. Se puede reanudar durante 90 días.
- Permisos: tabla `acceso_apps` (cuenta, app, rol) con `tiene_rol`. `es_dueno()` = dueño de la tienda; `es_tienda()` = dueño o vendedor. Sin rol en la tienda no se lee nada.
- La pantalla todavía decide "dueño o vendedor" con la tabla `duenos`. Al agregar o quitar un dueño hay que cambiar **las dos**.

## 2. Clientes y personas
- Cada cliente está ligado a la lista compartida `personas` (`clientes.persona_id`).
- Alta: se liga por teléfono o nombre, o crea la persona. No admite repetidos ni teléfonos de otra persona.
- Nombre y teléfono se sincronizan en ambos sentidos.
- **Quitar = desactivar** (`clientes.activo`): se conservan ventas y abonos, solo en la tienda. Agregarlo de nuevo lo reactiva. Un quitado con deuda vuelve a mostrarse.

## 3. Inicio de sesión
- Sesión única con las otras apps y selector en la raíz del sitio.
- Una cuenta sin acceso a la tienda regresa al selector sin cerrar su sesión.
- "Salir" cierra solo ese dispositivo.
- Versiones al 13 de diciembre: `app.js` v14, `clientes.js` v13, `inicio.js` v4.

## 4. Respaldos (sustituye a lo dicho sobre el miércoles)
- Diario, 3:00 a. m.: copia en la tabla `tienda_respaldos` (últimas 30).
- Martes, 8:00 a. m.: correo con las cuentas por cobrar y la copia completa adjunta (`.json`, lleva nombres y teléfonos).
- Restaurar: `tienda_restaurar(datos)` solo llena tablas vacías y nunca borra. Probada en un espacio temporal.
- La copia **no** incluye fotos, cuentas ni permisos, ni la estructura de la base.

## 5. Advertencias
- El documento 03 (script de instalación) **ya no reconstruye la base actual**: es anterior al proyecto compartido y a varios cambios. No usarlo para recuperar sin revisarlo antes.
- El SQL de diciembre está en `docs/migraciones/`, pero solo cubre clientes-personas y el respaldo.
