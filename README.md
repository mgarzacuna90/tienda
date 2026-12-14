# Tienda

> **Leer primero `docs/Tienda_05_Cambios_diciembre_2026.md`:** manda sobre los documentos 00 a 04 donde difieran.

App web (HTML + CSS + JavaScript, sin framework ni build) para administrar una tienda pequeña: inventario con caducidad por lotes, ventas con carrito, clientes con crédito y abonos, historial y resúmenes, lista de compras y catálogo público. La usan dos personas: el dueño y un vendedor. Se usa desde el celular.

- Frontend: sitio estático en GitHub Pages. Entradas: `index.html` (la app) y `catalogo.html` (catálogo público, página independiente).
- Backend: Supabase (Postgres, Auth, Storage y funciones SQL). Correo semanal con pg_cron + pg_net + Vault + Resend.
- Permisos por rol en la base (RLS): el vendedor lee y vende; el resto es solo del dueño (tabla `duenos`).
- Sin `package.json` ni proceso de build. Prueba de estructura con Node (sin dependencias): `node tests/estructura.test.js`.

## Estructura
```
index.html, catalogo.html          (siempre en la raíz: sus direcciones no cambian)
css/    styles, historial, vender, extras   (extras va al final y manda sobre los demás)
js/nucleo/app.js                   conexión a Supabase, estado global, roles, navegación
js/pantallas/                      productos, ventas, clientes, cuenta, comprar, pendientes, historial,
                                   resumen, configuracion, gastos, porcliente, caducidad
js/inicio.js                       entrar, salir y arranque (siempre al final)
docs/                              documentos 00 a 04 (guía, arquitectura, base de datos, script SQL, funcionalidades)
tests/estructura.test.js           revisa rutas, orden de carga, sintaxis, ids y que no haya claves secretas
```
**Orden de carga:** el de las etiquetas `<script>` de `index.html` (son scripts clásicos que comparten el ámbito global). Si agregas un archivo, agrégalo ahí con su `?v=N`; `js/nucleo/app.js` va primero e `inicio.js` al final.

## Documentación
- `CLAUDE.md`: reglas de trabajo e instrucciones de arranque.
- `docs/Tienda_00_Guia_para_nuevas_conversaciones_v5.md`: reglas de trabajo con el usuario y cómo arrancar.
- `docs/Tienda_01_Arquitectura_y_codigo_v7.md`: archivos, orden de carga, navegación, roles, funciones.
- `docs/Tienda_02_Base_de_datos_v6.md`: tablas, permisos (RLS), funciones SQL, tareas programadas.
- `docs/Tienda_03_Script_de_instalacion_SQL_v6.md`: todo el SQL para recrear la base desde cero.
- `docs/Tienda_04_Funcionalidades_decisiones_y_riesgos_v7.md`: qué existe, decisiones, riesgos y pendientes.

## Configuración
La dirección del proyecto y la clave pública (`sb_publishable_…`) están en `js/nucleo/app.js` (y en `catalogo.html`). La clave pública lo es por diseño. Cualquier otra clave (service_role, Resend) NUNCA debe ir en el repositorio.

## Despliegue
Sitio estático en GitHub Pages. Para actualizar: subir los archivos al repositorio (con sus carpetas), subir el `?v=N` de los archivos cambiados en `index.html` y recargar en el celular.
