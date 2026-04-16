-- ============================================================
--  TurismoIQ — Schema Supabase
--  Ejecutar en el SQL Editor de tu proyecto Supabase
-- ============================================================

-- Extensión para UUIDs
create extension if not exists "uuid-ossp";

-- ─────────────────────────────────────────
-- MUNICIPIOS
-- ─────────────────────────────────────────
create table municipios (
  id          uuid primary key default uuid_generate_v4(),
  nombre      text not null,
  provincia   text not null,
  poblacion   integer,
  logo_url    text,
  created_at  timestamptz default now()
);

-- ─────────────────────────────────────────
-- PERFILES DE USUARIO (extiende auth.users)
-- ─────────────────────────────────────────
create table perfiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  municipio_id  uuid references municipios(id),
  nombre        text,
  rol           text default 'editor',  -- 'admin' | 'editor' | 'viewer'
  created_at    timestamptz default now()
);

-- Helper: normalizar texto para evitar duplicados por mayúsculas/espacios
create or replace function normalize_text(v text)
returns text as $$
  select lower(trim(regexp_replace(coalesce(v, ''), '\s+', ' ', 'g')));
$$ language sql immutable;

create unique index if not exists municipios_nombre_provincia_unique_idx
  on municipios (normalize_text(nombre), normalize_text(provincia));

-- Helper: buscar o crear municipio durante el registro
create or replace function get_or_create_municipio(m_nombre text, m_provincia text)
returns uuid as $$
declare
  found_id uuid;
  clean_nombre text := trim(coalesce(m_nombre, ''));
  clean_provincia text := trim(coalesce(m_provincia, ''));
begin
  if clean_nombre = '' then
    return null;
  end if;

  if clean_provincia = '' then
    clean_provincia := 'No especificada';
  end if;

  select id into found_id
  from municipios
  where normalize_text(nombre) = normalize_text(clean_nombre)
    and normalize_text(provincia) = normalize_text(clean_provincia)
  limit 1;

  if found_id is not null then
    return found_id;
  end if;

  insert into municipios (nombre, provincia)
  values (clean_nombre, clean_provincia)
  returning id into found_id;

  return found_id;
end;
$$ language plpgsql security definer;

-- Trigger: crear perfil automáticamente al registrar usuario
create or replace function handle_new_user()
returns trigger as $$
declare
  municipio_uuid uuid;
begin
  municipio_uuid := get_or_create_municipio(
    new.raw_user_meta_data->>'municipio_nombre',
    new.raw_user_meta_data->>'municipio_provincia'
  );

  insert into perfiles (id, nombre, municipio_id)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nombre', split_part(new.email, '@', 1)),
    municipio_uuid
  );

  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- ─────────────────────────────────────────
-- DEMANDA — REGISTROS DE VISITANTES
-- ─────────────────────────────────────────
create table visitantes (
  id              uuid primary key default uuid_generate_v4(),
  municipio_id    uuid references municipios(id) not null,
  fecha           date not null,
  cantidad        integer not null default 1,
  -- Perfil
  origen_pais     text default 'Argentina',
  origen_provincia text,
  origen_ciudad   text,
  edad_rango      text,  -- '18-24','25-34','35-44','45-54','55-64','65+'
  genero          text,  -- 'M','F','Otro','No especifica'
  -- Viaje
  motivo          text,  -- 'Ocio','Negocios','VFR','Salud','Otro'
  tipo_grupo      text,  -- 'Solo','Pareja','Familia','Amigos','Grupo organizado'
  noches          integer default 0,
  -- Económico
  gasto_estimado  numeric(10,2),
  -- Canal
  canal_info      text,  -- 'RRSS','Web','Boca a boca','Agencia','Otro'
  -- Meta
  notas           text,
  created_at      timestamptz default now()
);

-- ─────────────────────────────────────────
-- DEMANDA — ENCUESTAS DE SATISFACCIÓN
-- ─────────────────────────────────────────
create table encuestas (
  id              uuid primary key default uuid_generate_v4(),
  municipio_id    uuid references municipios(id) not null,
  fecha           date not null,
  -- Puntuaciones 1-5
  punt_general    integer check (punt_general between 1 and 5),
  punt_alojamiento integer check (punt_alojamiento between 1 and 5),
  punt_gastronomia integer check (punt_gastronomia between 1 and 5),
  punt_atractivos  integer check (punt_atractivos between 1 and 5),
  punt_infraestructura integer check (punt_infraestructura between 1 and 5),
  punt_seguridad   integer check (punt_seguridad between 1 and 5),
  -- Intención
  volveria        boolean,
  recomendaria    boolean,
  comentarios     text,
  created_at      timestamptz default now()
);

-- ─────────────────────────────────────────
-- OFERTA — ESTABLECIMIENTOS
-- ─────────────────────────────────────────
create table establecimientos (
  id              uuid primary key default uuid_generate_v4(),
  municipio_id    uuid references municipios(id) not null,
  nombre          text not null,
  tipo            text not null,  -- 'Alojamiento','Gastronomia','Atractivo','Agencia','Transporte','Comercio'
  subtipo         text,
  direccion       text,
  lat             numeric(10,7),
  lng             numeric(10,7),
  telefono        text,
  email           text,
  web             text,
  categoria       text,  -- estrellas, tenedores, etc.
  capacidad       integer,
  activo          boolean default true,
  notas           text,
  created_at      timestamptz default now()
);

-- ─────────────────────────────────────────
-- OFERTA — OCUPACIÓN MENSUAL
-- ─────────────────────────────────────────
create table ocupacion (
  id                  uuid primary key default uuid_generate_v4(),
  establecimiento_id  uuid references establecimientos(id) not null,
  municipio_id        uuid references municipios(id) not null,
  anio                integer not null,
  mes                 integer not null check (mes between 1 and 12),
  plazas_disponibles  integer,
  plazas_ocupadas     integer,
  pernoctaciones      integer,
  ingresos_estimados  numeric(12,2),
  created_at          timestamptz default now(),
  unique (establecimiento_id, anio, mes)
);

-- ─────────────────────────────────────────
-- EVENTOS TURÍSTICOS
-- ─────────────────────────────────────────
create table eventos (
  id              uuid primary key default uuid_generate_v4(),
  municipio_id    uuid references municipios(id) not null,
  nombre          text not null,
  tipo            text,  -- 'Festival','Feria','Deportivo','Cultural','Religioso','Otro'
  fecha_inicio    date,
  fecha_fin       date,
  asistentes_estimados integer,
  asistentes_reales    integer,
  impacto_economico    numeric(12,2),
  notas           text,
  created_at      timestamptz default now()
);

-- ─────────────────────────────────────────
-- ROW LEVEL SECURITY (RLS)
-- ─────────────────────────────────────────
alter table municipios      enable row level security;
alter table perfiles        enable row level security;
alter table visitantes      enable row level security;
alter table encuestas       enable row level security;
alter table establecimientos enable row level security;
alter table ocupacion       enable row level security;
alter table eventos         enable row level security;

-- Helper: obtener municipio_id del usuario logueado
create or replace function my_municipio_id()
returns uuid as $$
  select municipio_id from perfiles where id = auth.uid();
$$ language sql security definer;

-- Políticas: cada usuario ve y edita solo su municipio
create policy "municipio_select" on municipios for select using (id = my_municipio_id());

create policy "visitantes_all" on visitantes for all
  using (municipio_id = my_municipio_id())
  with check (municipio_id = my_municipio_id());

create policy "encuestas_all" on encuestas for all
  using (municipio_id = my_municipio_id())
  with check (municipio_id = my_municipio_id());

create policy "establecimientos_all" on establecimientos for all
  using (municipio_id = my_municipio_id())
  with check (municipio_id = my_municipio_id());

create policy "ocupacion_all" on ocupacion for all
  using (municipio_id = my_municipio_id())
  with check (municipio_id = my_municipio_id());

create policy "eventos_all" on eventos for all
  using (municipio_id = my_municipio_id())
  with check (municipio_id = my_municipio_id());

create policy "perfil_own" on perfiles for all using (id = auth.uid());

-- ─────────────────────────────────────────
-- DATOS DE EJEMPLO (opcional)
-- ─────────────────────────────────────────
-- insert into municipios (nombre, provincia) values ('Villa Turismo', 'Córdoba');
