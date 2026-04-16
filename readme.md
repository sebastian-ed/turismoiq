# TurismoIQ

Proyecto listo para GitHub Pages.

## Estructura
- index.html
- dashboard.html
- demanda.html
- oferta.html
- reportes.html
- perfil.html
- css/style.css
- js/supabase.js
- supabase/schema.sql

## Importante
1. Configurá tus credenciales reales en `js/supabase.js`
2. Ejecutá completo `supabase/schema.sql` en Supabase
3. Recién después probá el registro

## Cambio clave
El registro ahora pide:
- nombre
- email
- municipio
- provincia
- contraseña

El trigger SQL crea o reutiliza el municipio automáticamente y genera el perfil del usuario.
