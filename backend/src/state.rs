use std::sync::Arc;

use dashmap::DashMap;
use sqlx::PgPool;
use tokio::sync::mpsc;
use uuid::Uuid;

use crate::{auth::JwkKey, config::Config};

pub type WsTx = mpsc::UnboundedSender<String>;

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: Arc<Config>,
    pub jwks: Arc<Vec<JwkKey>>,
    /// Active WebSocket connections mapped by user_id (replaces Pusher)
    pub hub: Arc<DashMap<Uuid, WsTx>>,
}

impl AppState {
    pub fn new(db: PgPool, config: Config, jwks: Vec<JwkKey>) -> Self {
        Self {
            db,
            config: Arc::new(config),
            jwks: Arc::new(jwks),
            hub: Arc::new(DashMap::new()),
        }
    }

    pub fn send_to_user(&self, user_id: Uuid, payload: &str) {
        if let Some(tx) = self.hub.get(&user_id) {
            let _ = tx.send(payload.to_string());
        }
    }

    pub fn is_online(&self, user_id: Uuid) -> bool {
        self.hub.contains_key(&user_id)
    }
}
