use axum::{
    extract::{
        Query, State,
        ws::{Message as WsMessage, WebSocket, WebSocketUpgrade},
    },
    response::IntoResponse,
};
use futures_util::{SinkExt, StreamExt};
use serde::{Deserialize, Serialize};
use tokio::sync::mpsc;
use uuid::Uuid;

use crate::{auth::verify_supabase_token, error::AppError, state::AppState};

#[derive(Debug, Deserialize)]
pub struct WsAuthQuery {
    pub token: String,
}

#[derive(Debug, Deserialize, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum WsClientEvent {
    Ping,
    Typing {
        conversation_id: Uuid,
        peer_user_id: Uuid,
        is_typing: bool,
    },
    GameInvite {
        conversation_id: Uuid,
        peer_user_id: Uuid,
        game_type: String,
    },
    // WebRTC P2P Voice Call Signaling (zero audio bandwidth on server!)
    CallOffer {
        peer_user_id: Uuid,
        caller_name: String,
        sdp: String,
    },
    CallAnswer {
        peer_user_id: Uuid,
        sdp: String,
    },
    CallIce {
        peer_user_id: Uuid,
        candidate: serde_json::Value,
    },
    CallEnd {
        peer_user_id: Uuid,
    },
    CallReject {
        peer_user_id: Uuid,
    },
    // Omi Telepath Random Blind Voice Matchmaking
    TelepathJoin {
        display_name: String,
    },
    TelepathLeave,
}

pub async fn ws_handler(
    ws: WebSocketUpgrade,
    Query(query): Query<WsAuthQuery>,
    State(state): State<AppState>,
) -> Result<impl IntoResponse, AppError> {
    let user_id = verify_supabase_token(
        &query.token,
        &state.jwks,
        state.config.supabase_jwt_secret.as_deref(),
    )?;
    Ok(ws.on_upgrade(move |socket| handle_socket(socket, state, user_id)))
}

async fn handle_socket(socket: WebSocket, state: AppState, user_id: Uuid) {
    let (mut sender, mut receiver) = socket.split();
    let (tx, mut rx) = mpsc::unbounded_channel::<String>();

    state.hub.insert(user_id, tx);
    tracing::info!(%user_id, "WebSocket connected");

    // Update last_seen_at in background
    let db_clone = state.db.clone();
    tokio::spawn(async move {
        let _ = sqlx::query("update public.profiles set last_seen_at = now() where id = $1")
            .bind(user_id)
            .execute(&db_clone)
            .await;
    });

    // Forward outgoing messages from hub -> client socket
    let send_task = tokio::spawn(async move {
        while let Some(text) = rx.recv().await {
            if sender.send(WsMessage::Text(text.into())).await.is_err() {
                break;
            }
        }
    });

    // Read incoming client events
    while let Some(Ok(msg)) = receiver.next().await {
        if let WsMessage::Text(text) = msg {
            if let Ok(event) = serde_json::from_str::<WsClientEvent>(&text) {
                match event {
                    WsClientEvent::Ping => {
                        state.send_to_user(user_id, r#"{"type":"pong"}"#);
                    }
                    WsClientEvent::Typing {
                        conversation_id,
                        peer_user_id,
                        is_typing,
                    } => {
                        let out = serde_json::json!({
                            "type": "typing",
                            "conversation_id": conversation_id,
                            "from_user_id": user_id,
                            "is_typing": is_typing
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::GameInvite {
                        conversation_id,
                        peer_user_id,
                        game_type,
                    } => {
                        let out = serde_json::json!({
                            "type": "game_invite",
                            "conversation_id": conversation_id,
                            "from_user_id": user_id,
                            "game_type": game_type
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::CallOffer {
                        peer_user_id,
                        caller_name,
                        sdp,
                    } => {
                        let out = serde_json::json!({
                            "type": "call_offer",
                            "from_user_id": user_id,
                            "caller_name": caller_name,
                            "sdp": sdp
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                        if !state.is_online(peer_user_id) {
                            crate::push::notify_user_async(
                                state.db.clone(),
                                peer_user_id,
                                format!("{caller_name} menelepon..."),
                                "Panggilan suara masuk di Hit Me Up".to_string(),
                                "call_offer",
                            );
                        }
                    }
                    WsClientEvent::CallAnswer { peer_user_id, sdp } => {
                        let out = serde_json::json!({
                            "type": "call_answer",
                            "from_user_id": user_id,
                            "sdp": sdp
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::CallIce {
                        peer_user_id,
                        candidate,
                    } => {
                        let out = serde_json::json!({
                            "type": "call_ice",
                            "from_user_id": user_id,
                            "candidate": candidate
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::CallEnd { peer_user_id } => {
                        let out = serde_json::json!({
                            "type": "call_end",
                            "from_user_id": user_id
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::CallReject { peer_user_id } => {
                        let out = serde_json::json!({
                            "type": "call_reject",
                            "from_user_id": user_id
                        });
                        state.send_to_user(peer_user_id, &out.to_string());
                    }
                    WsClientEvent::TelepathJoin { display_name } => {
                        let mut q = state.telepath_queue.lock().await;
                        q.retain(|(uid, _)| *uid != user_id && state.is_online(*uid));
                        if let Some((peer_id, peer_name)) = q.pop() {
                            drop(q);
                            let msg_for_me = serde_json::json!({
                                "type": "telepath_matched",
                                "peer_user_id": peer_id,
                                "peer_name": peer_name,
                                "should_initiate": true
                            });
                            let msg_for_peer = serde_json::json!({
                                "type": "telepath_matched",
                                "peer_user_id": user_id,
                                "peer_name": display_name,
                                "should_initiate": false
                            });
                            state.send_to_user(user_id, &msg_for_me.to_string());
                            state.send_to_user(peer_id, &msg_for_peer.to_string());
                        } else {
                            q.push((user_id, display_name));
                            state.send_to_user(user_id, r#"{"type":"telepath_waiting"}"#);
                        }
                    }
                    WsClientEvent::TelepathLeave => {
                        let mut q = state.telepath_queue.lock().await;
                        q.retain(|(uid, _)| *uid != user_id);
                    }
                }
            }
        } else if matches!(msg, WsMessage::Close(_)) {
            break;
        }
    }

    state.hub.remove(&user_id);
    {
        let mut q = state.telepath_queue.lock().await;
        q.retain(|(uid, _)| *uid != user_id);
    }
    send_task.abort();
    tracing::info!(%user_id, "WebSocket disconnected");
}
