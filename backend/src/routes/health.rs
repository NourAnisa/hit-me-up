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
