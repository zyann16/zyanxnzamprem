const { sendJson, readBody } = require('../_lib/qsr');
const { requireUser } = require('../_lib/supabase-admin');
module.exports = async function handler(req, res) {
  if (req.method !== 'PATCH') return sendJson(res, 405, { status: false, message: 'Method tidak diizinkan.' });
  try {
    const context = await requireUser(req, res);
    if (!context) return;
    const body = await readBody(req);
    const username = typeof body.username === 'string' ? body.username.trim().toLowerCase() : '';
    const display_name = typeof body.display_name === 'string' ? body.display_name.trim().slice(0, 60) : undefined;
    if (username && !/^[a-z0-9_]{3,24}$/.test(username)) return sendJson(res, 400, { status: false, message: 'Username harus 3–24 karakter, huruf kecil, angka, atau underscore.' });
    const update = {};
    if (username) update.username = username;
    if (display_name !== undefined) update.display_name = display_name;
    if (!Object.keys(update).length) return sendJson(res, 400, { status: false, message: 'Tidak ada data profil yang diubah.' });
    update.updated_at = new Date().toISOString();
    const { data, error } = await context.supabase.from('profiles').update(update).eq('id', context.user.id).select('id,username,display_name,role,account_type,request_limit,used_requests,referral_code').single();
    if (error) return sendJson(res, error.code === '23505' ? 409 : 400, { status: false, message: error.code === '23505' ? 'Username sudah digunakan.' : error.message });
    return sendJson(res, 200, { status: true, profile: data, message: 'Profil berhasil diperbarui.' });
  } catch (error) { return sendJson(res, error.statusCode || 500, { status: false, message: error.message || 'Gagal memperbarui profil.' }); }
};
