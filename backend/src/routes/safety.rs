use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use serde_json::{Value, json};
use uuid::Uuid;

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    models::{BlockedUser, CreateReportRequest},
    state::AppState,
};

pub async fn list_blocks(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Vec<BlockedUser>>> {
    let rows = sqlx::query_as::<_, BlockedUser>(
        r#"
        select b.blocked_id, p.username, p.display_name, p.avatar_url, b.created_at
        from public.blocked_users b
        join public.profiles p on p.id = b.blocked_id
        where b.blocker_id = $1
        order by b.created_at desc
        "#,
    )
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(rows))
}

pub async fn block_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(target_id): Path<Uuid>,
) -> AppResult<(StatusCode, Json<Value>)> {
    if target_id == auth.user_id {
        return Err(AppError::BadRequest("Cannot block yourself".to_string()));
    }

    sqlx::query(
        r#"
        insert into public.blocked_users (blocker_id, blocked_id)
        values ($1, $2)
        on conflict do nothing
        "#,
    )
    .bind(auth.user_id)
    .bind(target_id)
    .execute(&state.db)
    .await?;

    Ok((StatusCode::CREATED, Json(json!({ "blocked": target_id }))))
}

pub async fn unblock_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(target_id): Path<Uuid>,
) -> AppResult<(StatusCode, Json<Value>)> {
    sqlx::query("delete from public.blocked_users where blocker_id = $1 and blocked_id = $2")
        .bind(auth.user_id)
        .bind(target_id)
        .execute(&state.db)
        .await?;

    Ok((StatusCode::OK, Json(json!({ "unblocked": target_id }))))
}

pub async fn create_report(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateReportRequest>,
) -> AppResult<(StatusCode, Json<Value>)> {
    if req.reported_user_id == auth.user_id {
        return Err(AppError::BadRequest("Cannot report yourself".to_string()));
    }
    if !matches!(
        req.reason.as_str(),
        "spam" | "harassment" | "inappropriate_image" | "scam" | "other"
    ) {
        return Err(AppError::BadRequest("Invalid report reason".to_string()));
    }

    let report_id: Uuid = sqlx::query_scalar(
        r#"
        insert into public.user_reports (reporter_id, reported_user_id, message_id, reason, details)
        values ($1, $2, $3, $4, $5)
        returning id
        "#,
    )
    .bind(auth.user_id)
    .bind(req.reported_user_id)
    .bind(req.message_id)
    .bind(&req.reason)
    .bind(req.details.unwrap_or_default())
    .fetch_one(&state.db)
    .await?;

    Ok((
        StatusCode::CREATED,
        Json(json!({ "report_id": report_id, "status": "open" })),
    ))
}
