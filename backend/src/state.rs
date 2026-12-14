use std::sync::Arc;

use dashmap::DashMap;
use sqlx::PgPool;
use tokio::sync::{Mutex, mpsc};
use uuid::Uuid;

use crate::{auth::JwkKey, config::Config};

pub type WsTx = mpsc::UnboundedSender<String>;

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: Arc<Config>,
    pub jwks: Arc<Vec<JwkKey>>,
    /// Active WebSocket connections mapped by user_id
    pub hub: Arc<DashMap<Uuid, WsTx>>,
    /// Omi Telepath random voice matchmaking queue: (user_id, display_name)
    pub telepath_queue: Arc<Mutex<Vec<(Uuid, String)>>>,
}

impl AppState {
    pub fn new(db: PgPool, config: Config, jwks: Vec<JwkKey>) -> Self {
        Self {
            db,
            config: Arc::new(config),
            jwks: Arc::new(jwks),
            hub: Arc::new(DashMap::new()),
            telepath_queue: Arc::new(Mutex::new(Vec::new())),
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
