# Tienda — instrucciones para Claude

> **Leer primero `docs/Tienda_05_Cambios_diciembre_2026.md`:** manda sobre los documentos 00 a 04 donde difieran.

App web de una tienda pequeña (HTML/CSS/JS sin build + Supabase), usada por el dueño y un vendedor (persona mayor: todo debe ser muy cómodo). Lee `README.md` y, antes de proponer cambios, los documentos de `docs/` (el 00 tiene las reglas completas; aquí va lo esencial).

## Antes de tocar nada
1. Lee el código y el documento 01 (arquitectura). Si el documento y el código no coinciden, **manda el código y la base**.
2. Corre `node tests/estructura.test.js` y apunta el resultado base (11 pruebas, 0 fallas al 2026-12-11).
3. No supongas ni inventes: separa lo verificado en el código, lo verificado en la base, lo confirmado por el usuario y lo no verificado. Nunca digas que algo funciona si el usuario no lo ha confirmado.

## Reglas del proyecto
- **Cada archivo cambiado sube su `?v=N`** en `index.html` (caché del celular). Al subir cambios que quitan elementos del HTML: primero los `.js`/`.css` y `index.html` al final. Si `index.html` y varios `.js` dependen entre sí, todo en un solo commit.
- **Orden de carga:** el de los `<script>` de `index.html`. `js/nucleo/app.js` primero, `js/inicio.js` al final. Los scripts comparten el ámbito global.
- **Archivos nuevos:** agrégalos a `index.html` en su lugar, corre `node tests/estructura.test.js` y evita archivos de más de ~400 líneas.
- **Mover o renombrar un archivo** es un cambio aparte de modificar su contenido: nunca las dos cosas a la vez.
- **Supabase:** cambios de permisos o funciones primero en un proyecto de prueba, con SQL para deshacer, y aplicados cuando nadie esté vendiendo. SQL en bloques cortos, cada uno en una hoja nueva del SQL Editor; antes de correr, revisar el nombre del proyecto. Pruebas SQL terminan en `rollback` y usan un producto de nombre único.
- **Datos personales:** no escribir nombres, teléfonos ni correos reales en código ni documentos; al mostrar resultados, enmascararlos. El dueño lo decide la tabla `duenos` (no poner su correo en el repositorio, que es público); los botones solo del dueño usan la clase `solo-dueno`.
- **Seguridad:** nunca pedir ni guardar contraseñas, `service_role` ni claves de Resend. La clave `sb_publishable_…` es pública por diseño.
- **Antes de acciones destructivas** (borrar clientes, reiniciar historial, borrar un repositorio): avisar del riesgo y hacer respaldo primero.
- **Español de México**, moneda MXN en pesos enteros, sin centavos.

## Trabajo con el usuario
- Casi todo se hace desde el celular; sabe poco de programación: pasos numerados, cortos y claros, y una lista de «Para probar» al final. Indicar siempre dónde se hace cada cosa (Supabase o GitHub) y el nombre del archivo, si es nuevo o reemplazo.
- Subida a GitHub: «Add file → Upload files». Subir carpetas completas solo se puede desde una computadora; desde el celular se edita cada archivo con el lápiz (la ruta con carpetas, por ejemplo `js/pantallas/ventas.js`, funciona igual) o se crea con «Create new file» escribiendo la ruta completa.

## Al terminar un cambio
- Archivo del sitio → actualizar documento 01 (funciones y `?v=`). Cambio en Supabase → documentos 02 y 03. Funcionalidad o riesgo → documento 04.
- Correr `node tests/estructura.test.js`.
