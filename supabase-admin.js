const { createClient } = require('@supabase/supabase-js');
const { sendJson } = require('./qsr');

function getAdminClient() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) {
    const error = new Error('Konfigurasi Supabase server belum lengkap.');
    error.statusCode = 500;
    throw error;
  }
  return createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });
}

async function requireUser(req, res, ownerOnly = false) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) {
    sendJson(res, 401, { status: false, message: 'Silakan login terlebih dahulu.' });
    return null;
  }
  const supabase = getAdminClient();
  const { data: authData, error: authError } = await supabase.auth.getUser(token);
  if (authError || !authData.user) {
    sendJson(res, 401, { status: false, message: 'Sesi login tidak valid atau sudah berakhir.' });
    return null;
  }
  const { data: profile, error: profileError } = await supabase
    .from('profiles').select('id,username,display_name,role,account_type,request_limit,used_requests,referral_code')
    .eq('id', authData.user.id).single();
  if (profileError || !profile) {
    sendJson(res, 403, { status: false, message: 'Profil pengguna belum tersedia. Jalankan schema.sql di Supabase.' });
    return null;
  }
  if (ownerOnly && profile.role !== 'owner') {
    sendJson(res, 403, { status: false, message: 'Akses khusus owner.' });
    return null;
  }
  return { supabase, user: authData.user, profile };
}

module.exports = { getAdminClient, requireUser };
