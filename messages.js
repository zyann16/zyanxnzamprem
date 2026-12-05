const { sendJson, readBody } = require('../_lib/qsr');
const { getAdminClient } = require('../_lib/supabase-admin');

// Best-effort per-instance throttle. For high traffic, move this limiter to a shared store.
const rate = globalThis.__zyanChatRate || (globalThis.__zyanChatRate = new Map());
module.exports = async function handler(req, res) {
  try {
    const db = getAdminClient();
    if (req.method === 'GET') {
      const { data, error } = await db.from('global_chat').select('id,display_name,message,created_at').order('created_at', { ascending: false }).limit(60);
      if (error) throw error;
      return sendJson(res, 200, { status: true, messages: (data || []).reverse() });
    }
    if (req.method !== 'POST') return sendJson(res, 405, { status: false, message: 'Method tidak diizinkan.' });
    const body = await readBody(req);
    const display_name = typeof body.display_name === 'string' ? body.display_name.trim().replace(/[<>\r\n]/g, '').slice(0, 24) : '';
    const message = typeof body.message === 'string' ? body.message.trim().slice(0, 500) : '';
    if (display_name.length < 2) return sendJson(res, 400, { status: false, message: 'Nama samaran minimal 2 karakter.' });
    if (message.length < 1) return sendJson(res, 400, { status: false, message: 'Pesan tidak boleh kosong.' });
    const forwarded = req.headers['x-forwarded-for'] || req.socket?.remoteAddress || 'unknown';
    const ip = String(forwarded).split(',')[0].trim().slice(0, 80);
    const now = Date.now();
    const last = rate.get(ip) || 0;
    if (now - last < 4000) return sendJson(res, 429, { status: false, message: 'Tunggu 4 detik sebelum mengirim pesan lagi.' });
    rate.set(ip, now);
    if (rate.size > 2000) for (const [key, stamp] of rate) if (now - stamp > 60000) rate.delete(key);
    const { data, error } = await db.from('global_chat').insert({ display_name, message }).select('id,display_name,message,created_at').single();
    if (error) throw error;
    return sendJson(res, 201, { status: true, message: 'Pesan berhasil dikirim.', item: data });
  } catch (error) {
    return sendJson(res, 500, { status: false, message: error.message || 'Global Chat sedang bermasalah.' });
  }
};
