// ============================================================
//  TurismoIQ — Cliente Supabase + helpers de autenticación
//  Reemplazá SUPABASE_URL y SUPABASE_ANON_KEY con tus valores
// ============================================================

const SUPABASE_URL  = 'https://hggcbsjlodzapubtvwix.supabase.co';
const SUPABASE_ANON = 'sb_publishable_MU66OWWhysN1RMWNLkAV-g_Hrd4yH-s';

const { createClient } = supabase;
const sb = createClient(SUPABASE_URL, SUPABASE_ANON);

// ─────────────────────────────────────────
// AUTH
// ─────────────────────────────────────────
async function getSession() {
  const { data } = await sb.auth.getSession();
  return data.session;
}

async function getUser() {
  const { data } = await sb.auth.getUser();
  return data.user;
}

async function getPerfil() {
  const user = await getUser();
  if (!user) return null;
  const { data } = await sb.from('perfiles')
    .select('*, municipios(*)')
    .eq('id', user.id)
    .single();
  return data;
}

async function login(email, password) {
  return await sb.auth.signInWithPassword({ email, password });
}

async function register(email, password, nombre, municipioId) {
  const { data, error } = await sb.auth.signUp({
    email, password,
    options: { data: { nombre } }
  });
  if (error) return { error };
  // Actualizar perfil con municipio
  if (data.user) {
    await sb.from('perfiles')
      .update({ municipio_id: municipioId, nombre })
      .eq('id', data.user.id);
  }
  return { data };
}

async function logout() {
  await sb.auth.signOut();
  window.location.href = 'index.html';
}

async function changePassword(newPassword) {
  return await sb.auth.updateUser({ password: newPassword });
}

// ─────────────────────────────────────────
// GUARD: redirigir si no está logueado
// ─────────────────────────────────────────
async function requireAuth() {
  const session = await getSession();
  if (!session) window.location.href = 'index.html';
  return session;
}

// ─────────────────────────────────────────
// HELPERS CRUD GENÉRICOS
// ─────────────────────────────────────────
async function fetchAll(table, filters = {}, orderBy = 'created_at') {
  let q = sb.from(table).select('*').order(orderBy, { ascending: false });
  Object.entries(filters).forEach(([k, v]) => { q = q.eq(k, v); });
  const { data, error } = await q;
  if (error) console.error(`fetchAll(${table}):`, error);
  return data || [];
}

async function insertRow(table, row) {
  const { data, error } = await sb.from(table).insert(row).select().single();
  if (error) throw error;
  return data;
}

async function updateRow(table, id, row) {
  const { data, error } = await sb.from(table).update(row).eq('id', id).select().single();
  if (error) throw error;
  return data;
}

async function deleteRow(table, id) {
  const { error } = await sb.from(table).delete().eq('id', id);
  if (error) throw error;
}

// ─────────────────────────────────────────
// ANALYTICS — Demanda
// ─────────────────────────────────────────
async function getKpisDemanda(municipioId, anio) {
  const { data } = await sb.from('visitantes')
    .select('cantidad, noches, gasto_estimado, fecha, origen_provincia, motivo, genero, edad_rango, canal_info, tipo_grupo')
    .eq('municipio_id', municipioId)
    .gte('fecha', `${anio}-01-01`)
    .lte('fecha', `${anio}-12-31`);
  if (!data || data.length === 0) return null;

  const total     = data.reduce((s, r) => s + (r.cantidad || 1), 0);
  const noches    = data.reduce((s, r) => s + (r.noches || 0), 0);
  const gasto     = data.reduce((s, r) => s + (r.gasto_estimado || 0), 0);
  const estadiaProm = total > 0 ? (noches / total).toFixed(1) : 0;
  const gastoProm   = total > 0 ? (gasto / total).toFixed(0) : 0;

  // Distribuciones
  const dist = (field) => data.reduce((acc, r) => {
    const k = r[field] || 'No especifica';
    acc[k] = (acc[k] || 0) + (r.cantidad || 1);
    return acc;
  }, {});

  // Por mes
  const porMes = Array.from({ length: 12 }, (_, i) => {
    const m = String(i + 1).padStart(2, '0');
    return data
      .filter(r => r.fecha?.slice(5, 7) === m)
      .reduce((s, r) => s + (r.cantidad || 1), 0);
  });

  return {
    total, noches, gasto, estadiaProm, gastoProm,
    porMes,
    porOrigen:   dist('origen_provincia'),
    porMotivo:   dist('motivo'),
    porGenero:   dist('genero'),
    porEdad:     dist('edad_rango'),
    porCanal:    dist('canal_info'),
    porTipoGrupo: dist('tipo_grupo'),
  };
}

async function getKpisOcupacion(municipioId, anio) {
  const { data } = await sb.from('ocupacion')
    .select('*, establecimientos(nombre, tipo)')
    .eq('municipio_id', municipioId)
    .eq('anio', anio);
  if (!data || data.length === 0) return null;

  const totDisp  = data.reduce((s, r) => s + (r.plazas_disponibles || 0), 0);
  const totOcup  = data.reduce((s, r) => s + (r.plazas_ocupadas || 0), 0);
  const tasaOcup = totDisp > 0 ? ((totOcup / totDisp) * 100).toFixed(1) : 0;
  const ingresos = data.reduce((s, r) => s + (r.ingresos_estimados || 0), 0);

  const porMes = Array.from({ length: 12 }, (_, i) => {
    const mes = i + 1;
    const filas = data.filter(r => r.mes === mes);
    const disp = filas.reduce((s, r) => s + (r.plazas_disponibles || 0), 0);
    const ocup = filas.reduce((s, r) => s + (r.plazas_ocupadas || 0), 0);
    return disp > 0 ? +((ocup / disp) * 100).toFixed(1) : 0;
  });

  return { totDisp, totOcup, tasaOcup, ingresos, porMes, filas: data };
}

// ─────────────────────────────────────────
// MUNICIPIOS (para selector en registro)
// ─────────────────────────────────────────
async function getMunicipios() {
  const { data } = await sb.from('municipios').select('id, nombre, provincia').order('nombre');
  return data || [];
}
