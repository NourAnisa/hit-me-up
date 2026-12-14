# Hit Me Up — Clean-Room Rebuild (Rust + Supabase + Flutter)

Arsitektur ultra-ringan untuk rilis **Google Play Store** & **Apple App Store**.

## Struktur Proyek
- `supabase/migrations/0001_initial_schema.sql` — Skema PostgreSQL, RLS, dan Storage Buckets (`avatars`, `chat-images`) untuk Supabase.
- `backend/` — Server **Rust (`Axum` + `Tokio` WebSocket + `SQLx`)** pengganti backend lama & Pusher.
- `mobile/` — Aplikasi **Flutter** ultra-ringan (Auth + EULA, Discover by Country, Real-Time Chat + Kirim Gambar, Block & Report, Delete Account, serta 3 Mini-Game: *Catch Otter*, *Gun Strike*, *Find Me* + Leaderboard).

---

## 1. Setup Supabase
1. Buka dashboard proyek Supabase Anda → **SQL Editor**.
2. Jalankan seluruh isi `supabase/migrations/0001_initial_schema.sql`.

## 2. Jalankan Backend Rust
1. Salin `backend/.env.example` menjadi `backend/.env` dan isi:
   - `DATABASE_URL` (*Project Settings → Database → Connection String*)
   - `SUPABASE_URL` & `SUPABASE_JWT_SECRET` (*Project Settings → API*)
2. Jalankan server:
   ```powershell
   cd backend
   cargo run
   ```
3. Verifikasi server di `http://localhost:8080/healthz`.

## 3. Setup & Build Client Flutter (Android & iOS)
1. Pasang Flutter SDK di Windows:
   ```powershell
   winget install --id=Google.Flutter
   ```
2. Inisialisasi folder native Android & iOS lalu unduh paket:
   ```powershell
   cd mobile
   flutter create . --platforms=android,ios --org com.domainanda
   flutter pub get
   ```
3. Jalankan di emulator/HP dengan `--dart-define`:
   ```powershell
   flutter run `
     --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co `
     --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-KEY `
     --dart-define=API_BASE_URL=http://10.0.2.2:8080 `
     --dart-define=WS_BASE_URL=ws://10.0.2.2:8080
   ```
4. **Build Rilis Google Play Store (`.aab` super ringan):**
   ```powershell
   flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
   ```
5. **Build Rilis Apple App Store (`.ipa`, dijalankan di macOS / Codemagic / GitHub Actions macOS):**
   ```bash
   flutter build ipa --release --obfuscate --split-debug-info=build/symbols
   ```
