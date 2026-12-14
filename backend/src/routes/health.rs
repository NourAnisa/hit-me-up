use axum::{Json, extract::State, response::Html};
use serde_json::{Value, json};

use crate::state::AppState;

pub async fn healthz(State(state): State<AppState>) -> Json<Value> {
    Json(json!({
        "status": "ok",
        "online_users": state.hub.len()
    }))
}

pub async fn auth_verified() -> Html<&'static str> {
    Html(
        r#"<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Email Terverifikasi — Hit Me Up</title>
  <style>
    body { margin:0; font-family: system-ui, -apple-system, sans-serif; background:#002B6B; color:#fff; display:flex; align-items:center; justify-content:center; min-height:100vh; padding:24px; }
    .card { background:#fff; color:#111; max-width:380px; width:100%; border-radius:16px; padding:32px 24px; text-align:center; box-shadow:0 12px 32px rgba(0,0,0,0.25); }
    .badge { width:64px; height:64px; border-radius:50%; background:#FF6B35; color:#fff; font-size:32px; display:inline-flex; align-items:center; justify-content:center; margin-bottom:16px; }
    h1 { margin:0 0 8px; font-size:22px; color:#002B6B; }
    p { margin:0 0 20px; color:#555; font-size:15px; line-height:1.5; }
    .btn { display:inline-block; background:#FF6B35; color:#fff; text-decoration:none; padding:12px 24px; border-radius:10px; font-weight:700; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">✓</div>
    <h1>Email Berhasil Diverifikasi!</h1>
    <p>Akun <strong>Hit Me Up</strong> kamu sudah aktif. Silakan kembali ke aplikasi di HP atau browser lalu klik <strong>Sign In / Masuk</strong>.</p>
    <a class="btn" href="https://hit-me-up-web.onrender.com">Buka Hit Me Up Web</a>
  </div>
</body>
</html>"#,
    )
}

pub async fn privacy_policy() -> Html<&'static str> {
    Html(
        r#"<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Kebijakan Privasi — Hit Me Up</title>
  <style>
    body { margin:0; font-family: system-ui, -apple-system, sans-serif; background:#F5F7FB; color:#1F2937; padding:24px; line-height:1.65; }
    .wrap { max-width:740px; margin:0 auto; background:#fff; border-radius:14px; padding:32px; box-shadow:0 4px 18px rgba(0,43,107,0.08); }
    h1 { color:#002B6B; margin-top:0; }
    h2 { color:#FF6B35; font-size:18px; margin-top:24px; }
  </style>
</head>
<body>
  <div class="wrap">
    <h1>Kebijakan Privasi — Hit Me Up</h1>
    <p>Terakhir diperbarui: Desember 2026</p>
    <h2>1. Data yang Kami Kumpulkan</h2>
    <p>Kami hanya mengumpulkan data minimal yang diperlukan untuk menjalankan layanan: alamat email (untuk autentikasi), nama tampilan/username, negara, bio, gender/MBTI opsional, foto profil yang Anda unggah, pesan obrolan, serta skor mini-game.</p>
    <h2>2. Penggunaan Data &amp; Panggilan Suara</h2>
    <p>Panggilan suara (Voice Call / Telepath) berjalan secara langsung peer-to-peer (WebRTC) dan <strong>tidak direkam</strong> oleh server kami. Foto sementara dan avatar disimpan aman di penyimpanan terenkripsi Supabase.</p>
    <h2>3. Keamanan &amp; Moderasi UGC</h2>
    <p>Pengguna dapat memblokir pengguna lain atau melaporkan pesan/akun yang melanggar langsung dari dalam aplikasi.</p>
    <h2>4. Penghapusan Akun Permanen</h2>
    <p>Anda dapat menghapus akun dan seluruh data Anda secara permanen kapan saja melalui menu <strong>My Profile &rarr; Delete Account Permanently</strong> di dalam aplikasi.</p>
    <h2>5. Kontak</h2>
    <p>Untuk pertanyaan terkait privasi, hubungi pengembang melalui email dukungan resmi aplikasi.</p>
  </div>
</body>
</html>"#,
    )
}

pub async fn terms_of_use() -> Html<&'static str> {
    Html(
        r#"<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Syarat &amp; Ketentuan — Hit Me Up</title>
  <style>
    body { margin:0; font-family: system-ui, -apple-system, sans-serif; background:#F5F7FB; color:#1F2937; padding:24px; line-height:1.65; }
    .wrap { max-width:740px; margin:0 auto; background:#fff; border-radius:14px; padding:32px; box-shadow:0 4px 18px rgba(0,43,107,0.08); }
    h1 { color:#002B6B; margin-top:0; }
    h2 { color:#FF6B35; font-size:18px; margin-top:24px; }
  </style>
</head>
<body>
  <div class="wrap">
    <h1>Syarat &amp; Ketentuan (EULA) — Hit Me Up</h1>
    <h2>1. Aturan Komunitas</h2>
    <p>Pengguna dilarang keras mengirim spam, pelecehan, ujaran kebencian, penipuan, atau konten ilegal/tidak pantas melalui chat, foto, maupun panggilan suara.</p>
    <h2>2. Penindakan Pelanggaran</h2>
    <p>Kami berhak menangguhkan atau memblokir akun yang dilaporkan dan terbukti melanggar aturan komunitas.</p>
    <h2>3. Batasan Usia</h2>
    <p>Layanan ini ditujukan bagi pengguna berusia minimal 17 tahun sesuai ketentuan toko aplikasi.</p>
  </div>
</body>
</html>"#,
    )
}
