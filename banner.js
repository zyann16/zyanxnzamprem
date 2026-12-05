const { sendJson } = require('../_lib/qsr');
const { getAdminClient } = require('../_lib/supabase-admin');
module.exports = async function handler(req, res) {
  if (req.method !== 'GET') return sendJson(res, 405, { status: false, message: 'Method tidak diizinkan.' });
  try {
    const { data, error } = await getAdminClient().from('site_settings').select('value').eq('key', 'banner_url').maybeSingle();
    if (error) throw error;
    const url = typeof data?.value?.url === 'string' ? data.value.url : '';
    return sendJson(res, 200, { status: true, url });
  } catch (error) { return sendJson(res, 500, { status: false, message: error.message || 'Gagal memuat banner.' }); }
};
