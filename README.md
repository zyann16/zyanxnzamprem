# Zyanamprem — Public Dashboard

Dashboard langsung terbuka tanpa login pengguna. Menu publik: Dashboard, Create AM Prem, HD Photo, HD Video, Pengumuman, Request Fitur, dan Kontak. Menu AI Chat, Chat Global, Profil, dan tools lain tidak ditampilkan.

## Vercel Environment Variables
Tambahkan untuk Production, Preview, Development:
- `SUPABASE_URL` — URL project Supabase.
- `SUPABASE_SECRET_KEY` — Secret key Supabase, server-only. Jangan masukkan ke frontend/GitHub.
- `OWNER_PASSWORD` — password privat Owner. Buat password panjang dan unik. Jangan kirim password ke chat.
- `OWNER_SESSION_SECRET` — rahasia acak minimal 32 karakter, misalnya hasil `openssl rand -base64 48`.
- `QSR_API_KEY` dan `QSR_API_BASE_URL` — konfigurasi API AM Premium yang sudah dipakai.
- `FAL_KEY` — belum digunakan sampai provider HD dipilih.

Owner login menggunakan `POST /api/owner/auth`; backend membuat cookie HttpOnly, Secure, SameSite=Strict selama 8 jam. Dashboard Owner dan pengumuman owner memverifikasi cookie di server.

## Database
Schema awal sudah dibuat. Setelah mengganti source code, jalankan kembali `supabase/schema.sql` untuk mengizinkan request anonim (kolom `feature_requests.user_id` menjadi nullable). Backup database sebelum menjalankan perubahan di produksi.

## Catatan
HD Photo/HD Video masih berupa UI; provider dan endpoint proses/upload/result belum diimplementasikan. Banner global masih lokal, belum disimpan ke Supabase Storage.


## Banner bawaan
Banner anime laki-laki bernuansa navy/biru tersimpan di `assets/zyanamprem-banner.jpg` dan otomatis tampil pada dashboard. Rasio gambar lebar; CSS menyesuaikan crop secara responsif pada desktop dan HP.


## Banner URL
Banner bawaan disimpan sebagai WEBP dan ditampilkan melalui URL `/assets/zyanamprem-banner.webp` (bukan JPG). Owner juga dapat mengganti banner dengan URL gambar publik HTTPS di Owner Panel → Banner Website (URL). URL disimpan pada `site_settings` dengan key `banner_url` dan dipakai bersama oleh semua pengunjung. Gunakan direct image URL dari image host atau public Supabase Storage URL.

## Global Chat publik
Global Chat dapat dipakai tanpa akun menggunakan nama samaran. Pesan disimpan pada tabel `global_chat`; API `GET/POST /api/chat/messages` memvalidasi nama/pesan dan menerapkan jeda kirim 4 detik per alamat IP (best-effort per instance serverless). Untuk trafik besar, pindahkan rate limit ke Redis atau mekanisme shared store.

Jalankan ulang `supabase/schema.sql` agar tabel `global_chat` dibuat. Pastikan `SUPABASE_URL` dan `SUPABASE_SECRET_KEY` tersedia di Vercel karena API chat dan banner berjalan di backend.


## AM Premium usage limit
Zyanamprem does not add an application-side daily/monthly usage counter or per-account quota to the AM Premium send/verify endpoints. Requests are forwarded to the configured QSR API. Actual availability, fair-use limits, throttling, or quotas imposed by QSR/Alight Motion remain controlled by those providers and cannot be removed by this website.
