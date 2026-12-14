use axum::{
    Json,
    extract::{Path, Query, State},
};
use serde_json::json;
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    models::{
        Conversation, ConversationSummary, CreateConversationRequest, Message, PaginationQuery,
        SendMessageRequest,
    },
    state::AppState,
};

fn ordered_pair(a: Uuid, b: Uuid) -> (Uuid, Uuid) {
    if a < b { (a, b) } else { (b, a) }
}

pub async fn list_conversations(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Vec<serde_json::Value>>> {
    let rows = sqlx::query_as::<_, ConversationSummary>(
        r#"
        select
            c.id,
            case when c.user_a = $1 then c.user_b else c.user_a end as peer_user_id,
            coalesce(nullif(p.display_name, ''), p.username) as peer_name,
            p.avatar_url as peer_avatar_url,
            trim(p.country_code) as peer_country,
            coalesce(lm.content, '') as last_message,
            coalesce(lm.message_type, 'text') as last_message_type,
            c.last_message_at,
            (
                select count(*) from public.messages um
                where um.conversation_id = c.id
                  and um.sender_id <> $1
                  and um.read_at is null
            ) as unread_count
        from public.conversations c
        join public.profiles p
          on p.id = (case when c.user_a = $1 then c.user_b else c.user_a end)
        left join lateral (
            select m.content, m.message_type
            from public.messages m
            where m.conversation_id = c.id
            order by m.created_at desc
            limit 1
        ) lm on true
        where c.user_a = $1 or c.user_b = $1
        order by c.last_message_at desc
        limit 50
        "#,
    )
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    let enriched = rows
        .into_iter()
        .map(|r| {
            let online = state.is_online(r.peer_user_id);
            json!({
                "id": r.id,
                "peer_user_id": r.peer_user_id,
                "peer_name": r.peer_name,
                "peer_avatar_url": r.peer_avatar_url,
                "peer_country": r.peer_country,
                "peer_online": online,
                "last_message": r.last_message,
                "last_message_type": r.last_message_type,
                "last_message_at": r.last_message_at,
                "unread_count": r.unread_count,
            })
        })
        .collect();

    Ok(Json(enriched))
}

pub async fn mark_conversation_read(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(conversation_id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    sqlx::query(
        r#"
        update public.messages
        set read_at = now()
        where conversation_id = $1
          and sender_id <> $2
          and read_at is null
        "#,
    )
    .bind(conversation_id)
    .bind(auth.user_id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({ "ok": true })))
}

pub async fn get_or_create_conversation(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateConversationRequest>,
) -> AppResult<Json<Conversation>> {
    if req.peer_user_id == auth.user_id {
        return Err(AppError::BadRequest("Cannot chat with yourself".to_string()));
    }

    // Enforce block check
    let blocked: bool = sqlx::query_scalar(
        r#"
        select exists(
            select 1 from public.blocked_users
            where (blocker_id = $1 and blocked_id = $2)
               or (blocker_id = $2 and blocked_id = $1)
        )
        "#,
    )
    .bind(auth.user_id)
    .bind(req.peer_user_id)
    .fetch_one(&state.db)
    .await?;

    if blocked {
        return Err(AppError::Forbidden("Conversation blocked".to_string()));
    }

    let (user_a, user_b) = ordered_pair(auth.user_id, req.peer_user_id);

    let conv = sqlx::query_as::<_, Conversation>(
        r#"
        insert into public.conversations (user_a, user_b)
        values ($1, $2)
        on conflict (user_a, user_b)
        do update set last_message_at = public.conversations.last_message_at
        returning id, user_a, user_b, last_message_at, created_at
        "#,
    )
    .bind(user_a)
    .bind(user_b)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(conv))
}

pub async fn list_messages(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(conversation_id): Path<Uuid>,
    Query(query): Query<PaginationQuery>,
) -> AppResult<Json<Vec<Message>>> {
    // Verify participant
    let is_member: bool = sqlx::query_scalar(
        "select exists(select 1 from public.conversations where id = $1 and (user_a = $2 or user_b = $2))",
    )
    .bind(conversation_id)
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    if !is_member {
        return Err(AppError::Forbidden("Not a participant of this conversation".to_string()));
    }

    let limit = query.limit.unwrap_or(50).clamp(1, 100);
    let rows = sqlx::query_as::<_, Message>(
        r#"
        select id, conversation_id, sender_id, message_type, content, image_url, metadata, read_at, created_at
        from public.messages
        where conversation_id = $1
          and ($2::timestamptz is null or created_at < $2)
        order by created_at desc
        limit $3
        "#,
    )
    .bind(conversation_id)
    .bind(query.before)
    .bind(limit)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(rows))
}

pub async fn send_message(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(conversation_id): Path<Uuid>,
    Json(req): Json<SendMessageRequest>,
) -> AppResult<Json<Message>> {
    let conv = sqlx::query_as::<_, Conversation>(
        "select id, user_a, user_b, last_message_at, created_at from public.conversations where id = $1",
    )
    .bind(conversation_id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Conversation not found".to_string()))?;

    let peer_id = if conv.user_a == auth.user_id {
        conv.user_b
    } else if conv.user_b == auth.user_id {
        conv.user_a
    } else {
        return Err(AppError::Forbidden("Not a participant".to_string()));
    };

    let msg_type = req.message_type.unwrap_or_else(|| "text".to_string());
    if !matches!(
        msg_type.as_str(),
        "text" | "image" | "voice" | "game_invite" | "game_result"
    ) {
        return Err(AppError::BadRequest("Invalid message_type".to_string()));
    }

    let content = req.content.unwrap_or_default();
    let metadata = req.metadata.unwrap_or_else(|| json!({}));

    let msg = sqlx::query_as::<_, Message>(
        r#"
        insert into public.messages (conversation_id, sender_id, message_type, content, image_url, metadata)
        values ($1, $2, $3, $4, $5, $6)
        returning id, conversation_id, sender_id, message_type, content, image_url, metadata, read_at, created_at
        "#,
    )
    .bind(conversation_id)
    .bind(auth.user_id)
    .bind(&msg_type)
    .bind(&content)
    .bind(&req.image_url)
    .bind(&metadata)
    .fetch_one(&state.db)
    .await?;

    // Bump conversation last_message_at
    let _ = sqlx::query("update public.conversations set last_message_at = now() where id = $1")
        .bind(conversation_id)
        .execute(&state.db)
        .await;

    // Increment Hey! popularity counter & record hey_likes (Omi "See Who Likes You")
    if content.contains("Hey!") && content.len() <= 12 {
        let _ = sqlx::query("update public.profiles set hey_count = hey_count + 1 where id = $1")
            .bind(peer_id)
            .execute(&state.db)
            .await;
        let _ = sqlx::query(
            "insert into public.hey_likes (sender_id, receiver_id) values ($1, $2) on conflict do nothing",
        )
        .bind(auth.user_id)
        .bind(peer_id)
        .execute(&state.db)
        .await;
    }

    // Push real-time event via WebSocket hub
    let ws_event = json!({
        "type": "new_message",
        "message": &msg
    })
    .to_string();
    state.send_to_user(peer_id, &ws_event);

    // Dispatch push notification if recipient is offline
    if !state.is_online(peer_id) {
        let preview = if msg_type == "image" {
            "Mengirim foto sementara (3d)".to_string()
        } else if msg_type == "voice" {
            "Mengirim pesan suara 🎤".to_string()
        } else {
            content.chars().take(80).collect()
        };
        crate::push::notify_user_async(
            state.db.clone(),
            peer_id,
            "Pesan Baru di Hit Me Up".to_string(),
            preview,
            "new_message",
        );
    }

    Ok(Json(msg))
}
