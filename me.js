const { sendJson } = require('../_lib/qsr');
const { requireUser } = require('../_lib/supabase-admin');
module.exports = async function handler(req, res) {
  if (req.method !== 'GET') return sendJson(res, 405, { status: false, message: 'Method tidak diizinkan.' });
  try {
    const context = await requireUser(req, res);
    if (!context) return;
    return sendJson(res, 200, { status: true, user: { id: context.user.id, email: context.user.email }, profile: context.profile });
  } catch (error) {
    return sendJson(res, error.statusCode || 500, { status: false, message: error.message || 'Gagal memuat profil.' });
  }
};
