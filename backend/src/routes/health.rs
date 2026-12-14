use axum::{Json, extract::State};
use serde_json::{Value, json};

use crate::state::AppState;

pub async fn healthz(State(state): State<AppState>) -> Json<Value> {
    Json(json!({
        "status": "ok",
        "online_users": state.hub.len()
    }))
}
