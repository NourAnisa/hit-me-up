use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    models::{GameScore, LeaderboardEntry, SubmitScoreRequest},
    state::AppState,
};

fn validate_game_type(game_type: &str) -> Result<(), AppError> {
    if matches!(game_type, "catch_otter" | "gun_strike" | "find_me") {
        Ok(())
    } else {
        Err(AppError::BadRequest(
            "game_type must be one of: catch_otter, gun_strike, find_me".to_string(),
        ))
    }
}

pub async fn submit_score(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<SubmitScoreRequest>,
) -> AppResult<(StatusCode, Json<GameScore>)> {
    validate_game_type(&req.game_type)?;
    if req.score < 0 || req.score > 1_000_000 {
        return Err(AppError::BadRequest("Invalid score range".to_string()));
    }

    let record = sqlx::query_as::<_, GameScore>(
        r#"
        insert into public.game_scores (user_id, conversation_id, game_type, score, duration_ms)
        values ($1, $2, $3, $4, $5)
        returning id, user_id, conversation_id, game_type, score, duration_ms, played_at
        "#,
    )
    .bind(auth.user_id)
    .bind(req.conversation_id)
    .bind(&req.game_type)
    .bind(req.score)
    .bind(req.duration_ms.unwrap_or(0).max(0))
    .fetch_one(&state.db)
    .await?;

    // Reward +5 Otter Coins for playing a mini-game!
    let _ = sqlx::query("update public.profiles set otter_coins = otter_coins + 5 where id = $1")
        .bind(auth.user_id)
        .execute(&state.db)
        .await;

    Ok((StatusCode::CREATED, Json(record)))
}

pub async fn leaderboard(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(game_type): Path<String>,
) -> AppResult<Json<Vec<LeaderboardEntry>>> {
    validate_game_type(&game_type)?;

    let entries = sqlx::query_as::<_, LeaderboardEntry>(
        r#"
        select p.id as user_id,
               p.username,
               p.display_name,
               trim(p.country_code) as country_code,
               p.avatar_url,
               max(gs.score) as best_score
        from public.game_scores gs
        join public.profiles p on p.id = gs.user_id
        where gs.game_type = $1
          and p.is_banned = false
        group by p.id, p.username, p.display_name, p.country_code, p.avatar_url
        order by best_score desc
        limit 50
        "#,
    )
    .bind(&game_type)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(entries))
}
