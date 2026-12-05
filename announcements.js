const { sendJson } = require('./_lib/qsr');
const { getAdminClient } = require('./_lib/supabase-admin');
module.exports = async function handler(req, res) {
  if (req.method !== 'GET') return sendJson(res, 405, { status: false, message: 'Method tidak diizinkan.' });
  try {
    const db = getAdminClient();
    const { data, error } = await db.from('announcements').select('id,title,body,created_at').eq('is_published', true).order('created_at', { ascending: false }).limit(30);
    if (error) throw error;
    return sendJson(res, 200, { status: true, announcements: data });
  } catch (error) { return sendJson(res, 500, { status: false, message: error.message || 'Gagal memuat pengumuman.' }); }
};
