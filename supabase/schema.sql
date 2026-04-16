-- ============================================================
--  TurismoIQ — Schema Supabase
--  Ejecutar completo en el SQL Editor de tu proyecto Supabase
--  Esta versión crea municipio + perfil automáticamente al registrarse
-- ============================================================

create extension if not exists "uuid-ossp";

drop trigger if exists on_auth_user_created on auth.users;
drop function if exists public.handle_new_user();
drop function if exists public.my_municipio_id();

create table if not exists municipios (
  id          uuid primary key default uuid_generate_v4(),
  nombre      text not null,
  provincia   text not null,
  poblacion   integer,
  logo_url    text,
  created_at  timestamptz default now()
);

create unique index if not exists municipios_nombre_provincia_uidx
  on municipios (lower(nombre), lower(provincia));

create table if not exists perfiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  municipio_id  uuid references municipios(id),
  nombre        text,
  rol           text default 'editor',
  created_at    timestamptz default now()
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_nombre text;
  v_municipio text;
  v_provincia text;
  v_municipio_id uuid;
begin
  v_nombre := nullif(trim(coalesce(new.raw_user_meta_data->>'nombre', '')), '');
  v_municipio := nullif(trim(coalesce(new.raw_user_meta_data->>'municipio', '')), '');
  v_provincia := nullif(trim(coalesce(new.raw_user_meta_data->>'provincia', '')), '');

  if v_municipio is not null and v_provincia is not null then
    insert into public.municipios (nombre, provincia)
    values (v_municipio, v_provincia)
    on conflict (lower(nombre), lower(provincia)) do nothing;

    select id into v_municipio_id
    from public.municipios
    where lower(nombre) = lower(v_municipio)
      and lower(provincia) = lower(v_provincia)
    limit 1;
  end if;

  insert into public.perfiles (id, municipio_id, nombre)
  values (new.id, v_municipio_id, coalesce(v_nombre, split_part(new.email, '@', 1)));

  return new;
exception
  when others then
    raise log 'handle_new_user error for user %: %', new.id, sqlerrm;
    raise;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create table if not exists visitantes (
  id               uuid primary key default uuid_generate_v4(),
  municipio_id     uuid references municipios(id) not null,
  fecha            date not null,
  cantidad         integer not null default 1,
  origen_pais      text default 'Argentina',
  origen_provincia text,
  origen_ciudad    text,
  edad_rango       text,
  genero           text,
  motivo           text,
  tipo_grupo       text,
  noches           integer default 0,
  gasto_estimado   numeric(10,2),
  canal_info       text,
  notas            text,
  created_at       timestamptz default now()
);

create table if not exists encuestas (
  id                   uuid primary key default uuid_generate_v4(),
  municipio_id         uuid references municipios(id) not null,
  fecha                date not null,
  punt_general         integer check (punt_general between 1 and 5),
  punt_alojamiento     integer check (punt_alojamiento between 1 and 5),
  punt_gastronomia     integer check (punt_gastronomia between 1 and 5),
  punt_atractivos      integer check (punt_atractivos between 1 and 5),
  punt_infraestructura integer check (punt_infraestructura between 1 and 5),
  punt_seguridad       integer check (punt_seguridad between 1 and 5),
  volveria             boolean,
  recomendaria         boolean,
  comentarios          text,
  created_at           timestamptz default now()
);

create table if not exists establecimientos (
  id           uuid primary key default uuid_generate_v4(),
  municipio_id uuid references municipios(id) not null,
  nombre       text not null,
  tipo         text not null,
  subtipo      text,
  direccion    text,
  lat          numeric(10,7),
  lng          numeric(10,7),
  telefono     text,
  email        text,
  web          text,
  categoria    text,
  capacidad    integer,
  activo       boolean default true,
  notas        text,
  created_at   timestamptz default now()
);

create table if not exists ocupacion (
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

create table if not exists eventos (
  id                    uuid primary key default uuid_generate_v4(),
  municipio_id          uuid references municipios(id) not null,
  nombre                text not null,
  tipo                  text,
  fecha_inicio          date,
  fecha_fin             date,
  asistentes_estimados  integer,
  asistentes_reales     integer,
  impacto_economico     numeric(12,2),
  notas                 text,
  created_at            timestamptz default now()
);

alter table municipios enable row level security;
alter table perfiles enable row level security;
alter table visitantes enable row level security;
alter table encuestas enable row level security;
alter table establecimientos enable row level security;
alter table ocupacion enable row level security;
alter table eventos enable row level security;

create or replace function public.my_municipio_id()
returns uuid
language sql
security definer
set search_path = public
as $$
  select municipio_id from public.perfiles where id = auth.uid();
$$;

drop policy if exists "municipio_select" on municipios;
drop policy if exists "visitantes_all" on visitantes;
drop policy if exists "encuestas_all" on encuestas;
drop policy if exists "establecimientos_all" on establecimientos;
drop policy if exists "ocupacion_all" on ocupacion;
drop policy if exists "eventos_all" on eventos;
drop policy if exists "perfil_own" on perfiles;

create policy "municipio_select" on municipios for select using (id = public.my_municipio_id());

create policy "visitantes_all" on visitantes for all
  using (municipio_id = public.my_municipio_id())
  with check (municipio_id = public.my_municipio_id());

create policy "encuestas_all" on encuestas for all
  using (municipio_id = public.my_municipio_id())
  with check (municipio_id = public.my_municipio_id());

create policy "establecimientos_all" on establecimientos for all
  using (municipio_id = public.my_municipio_id())
  with check (municipio_id = public.my_municipio_id());

create policy "ocupacion_all" on ocupacion for all
  using (municipio_id = public.my_municipio_id())
  with check (municipio_id = public.my_municipio_id());

create policy "eventos_all" on eventos for all
  using (municipio_id = public.my_municipio_id())
  with check (municipio_id = public.my_municipio_id());

create policy "perfil_own" on perfiles for all
  using (id = auth.uid())
  with check (id = auth.uid());
