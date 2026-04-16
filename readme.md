# TurismoIQ 🗺️
**Plataforma de Inteligencia Turística para Municipios Argentinos**

> Convertí datos en decisiones estratégicas para tu destino.

---

## 📁 Estructura del proyecto

```
turismoiq/
├── index.html          # Login / Registro / Reset password
├── dashboard.html      # Panel principal con KPIs y gráficos
├── demanda.html        # Gestión de visitantes y encuestas
├── oferta.html         # Establecimientos y ocupación
├── reportes.html       # Exportación Excel y PDF
├── perfil.html         # Perfil de usuario y cambio de contraseña
├── css/
│   └── style.css       # Estilos globales
├── js/
│   └── supabase.js     # Cliente Supabase + helpers
└── supabase/
    └── schema.sql      # Esquema completo de base de datos
```

---

## 🚀 Instalación paso a paso

### 1. Crear proyecto en Supabase

1. Entrá a [supabase.com](https://supabase.com) y creá una cuenta
2. Creá un nuevo proyecto (guardá la contraseña de la DB)
3. Esperá que el proyecto se inicialice (~2 min)

### 2. Ejecutar el schema

1. En tu proyecto Supabase, andá a **SQL Editor**
2. Copiá el contenido de `supabase/schema.sql`
3. Pegalo y ejecutalo con **Run**
4. Verificá que las tablas se crearon en **Table Editor**

### 3. Municipios

Ya no necesitás precargar municipios manualmente para registrar usuarios.
Cada usuario puede escribir su municipio y provincia al crear la cuenta, y el sistema lo crea automáticamente si no existe.

### 4. Configurar credenciales

En `js/supabase.js`, reemplazá las dos primeras líneas:
```javascript
const SUPABASE_URL  = 'https://TU_PROYECTO.supabase.co';
const SUPABASE_ANON = 'TU_ANON_KEY';
```

**¿Dónde encontrarlas?**
- En Supabase → **Settings** → **API**
- `Project URL` → va en `SUPABASE_URL`
- `anon public` → va en `SUPABASE_ANON`

### 5. Subir a GitHub Pages (opcional)

```bash
git init
git add .
git commit -m "Initial commit - TurismoIQ"
git branch -M main
git remote add origin https://github.com/TU_USUARIO/turismoiq.git
git push -u origin main
```

Luego en GitHub → **Settings** → **Pages** → Source: `main` → `/root`

---

## 👤 Crear el primer usuario admin

1. Abrí `index.html` en tu navegador
2. Hacé clic en **Crear cuenta**
3. Completá los datos, escribí municipio y provincia
4. Si ese municipio no existe, el sistema lo crea automáticamente
5. Confirmá el email (revisá la bandeja de entrada)
6. Iniciá sesión

> **Para asignar rol admin**, ejecutá en Supabase SQL Editor:
> ```sql
> UPDATE perfiles SET rol = 'admin' WHERE id = 'UUID_DEL_USUARIO';
> ```

---

## 📊 Módulos

| Módulo | Descripción |
|--------|------------|
| **Dashboard** | KPIs automáticos, 6 gráficos, selector de año |
| **Demanda** | Registro de visitantes (perfil completo), encuestas de satisfacción |
| **Oferta** | Establecimientos turísticos, ocupación mensual |
| **Reportes** | Excel multi-hoja, PDF ejecutivo, exportaciones específicas |
| **Perfil** | Datos de usuario, cambio de contraseña, edición de municipio (admin) |

---

## 🔐 Seguridad (Row Level Security)

Cada municipio solo puede ver y editar **sus propios datos**. La seguridad está implementada directamente en Supabase mediante políticas RLS. No hay forma de que un municipio acceda a datos de otro.

---

## 🛠️ Tecnologías

- **Frontend:** HTML5 + CSS3 + JavaScript vanilla
- **Base de datos:** Supabase (PostgreSQL)
- **Autenticación:** Supabase Auth
- **Gráficos:** Chart.js
- **Excel:** SheetJS (XLSX)
- **PDF:** jsPDF + jsPDF AutoTable
- **Tipografía:** Inter (Google Fonts)

---

## 📝 Personalización

### Agregar nuevos campos a visitantes
1. Agregá la columna en Supabase: `ALTER TABLE visitantes ADD COLUMN nuevo_campo text;`
2. Agregá el input en el modal de `demanda.html`
3. Incluí el campo en `saveVisitante()` en `demanda.html`

### Cambiar colores del tema
Editá las variables CSS en `css/style.css`:
```css
:root {
  --primary:  #0057A8;  /* Azul principal */
  --accent:   #00A878;  /* Verde acento   */
}
```

---

## ❓ Soporte

Para configurar o extender la plataforma, revisá la [documentación de Supabase](https://supabase.com/docs).
