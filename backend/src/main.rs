mod auth;
mod config;
mod error;
mod models;
mod push;
mod routes;
mod state;
mod ws;

use std::{net::SocketAddr, str::FromStr};

use axum::{
    Router,
    routing::{get, post},
};
use sqlx::postgres::{PgConnectOptions, PgPoolOptions};
use tower_http::{
    cors::{Any, CorsLayer},
    trace::TraceLayer,
};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

use crate::{config::Config, state::AppState};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    dotenvy::dotenv().ok();

    tracing_subscriber::registry()
        .with(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "hitmeup_backend=info,tower_http=info".into()),
        )
        .with(tracing_subscriber::fmt::layer())
        .init();

    let config = Config::from_env()?;
    let jwks = auth::fetch_supabase_jwks(&config.supabase_url).await;
    // Disable client-side prepared statement caching for Supabase Supavisor Pooler compatibility
    let connect_opts = PgConnectOptions::from_str(&config.database_url)?
        .statement_cache_capacity(0);
    let db = PgPoolOptions::new()
        .max_connections(10)
        .connect_with(connect_opts)
        .await?;

    let addr: SocketAddr = format!("{}:{}", config.host, config.port).parse()?;
    let state = AppState::new(db, config, jwks);

    let app = Router::new()
        .route("/healthz", get(routes::health::healthz))
        .route("/auth/verified", get(routes::health::auth_verified))
        .route("/privacy", get(routes::health::privacy_policy))
        .route("/terms", get(routes::health::terms_of_use))
        .route("/ws", get(ws::ws_handler))
        // Profile & Discovery
        .route(
            "/api/v1/me",
            get(routes::profiles::get_me)
                .patch(routes::profiles::update_me)
                .delete(routes::profiles::delete_me),
        )
        .route("/api/v1/users/discover", get(routes::profiles::discover_users))
        // Conversations & Messages
        .route(
            "/api/v1/conversations",
            get(routes::chat::list_conversations).post(routes::chat::get_or_create_conversation),
        )
        .route(
            "/api/v1/conversations/{id}/messages",
            get(routes::chat::list_messages).post(routes::chat::send_message),
        )
        .route(
            "/api/v1/conversations/{id}/read",
            post(routes::chat::mark_conversation_read),
        )
        // Safety & Store Compliance (Block & Report)
        .route("/api/v1/blocks", get(routes::safety::list_blocks))
        .route(
            "/api/v1/blocks/{user_id}",
            post(routes::safety::block_user).delete(routes::safety::unblock_user),
        )
        .route("/api/v1/reports", post(routes::safety::create_report))
        // Mini-Games (Catch Otter, Gun Strike, Find Me)
        .route("/api/v1/games/scores", post(routes::games::submit_score))
        .route(
            "/api/v1/games/leaderboard/{game_type}",
            get(routes::games::leaderboard),
        )
        // Omi-style Features (See Who Hey!'d Me, Turbo Boost, Daily Love-Style Quiz)
        .route("/api/v1/omi/who-heyed-me", get(routes::omi::who_heyed_me))
        .route("/api/v1/omi/checkin", post(routes::omi::daily_checkin))
        .route("/api/v1/omi/boost", post(routes::omi::activate_boost))
        .route(
            "/api/v1/omi/quiz",
            get(routes::omi::get_daily_quiz).post(routes::omi::submit_daily_quiz),
        )
        .layer(CorsLayer::new().allow_origin(Any).allow_methods(Any).allow_headers(Any))
        .layer(TraceLayer::new_for_http())
        .with_state(state);

    tracing::info!("Hit Me Up Rust backend listening on http://{addr}");
    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app).await?;

    Ok(())
}
