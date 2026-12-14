use axum::{Json, extract::State};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use sqlx::FromRow;
use uuid::Uuid;

use crate::{auth::AuthUser, error::{AppError, AppResult}, state::AppState};

#[derive(Debug, FromRow, Serialize)]
struct HeySenderRow {
    sender_id: Uuid,
    username: String,
    display_name: String,
    country_code: String,
    mbti: String,
    gender: String,
    created_at: DateTime<Utc>,
}

/// Omi "See Who Likes / Sent Hey! to You"
/// Non-VIP users see total count + blurred teaser cards; VIP users see full profiles.
pub async fn who_heyed_me(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    let is_vip: bool = sqlx::query_scalar("select is_vip from public.profiles where id = $1")
        .bind(auth.user_id)
        .fetch_optional(&state.db)
        .await?
        .unwrap_or(false);

    let rows = sqlx::query_as::<_, HeySenderRow>(
        r#"
        select h.sender_id, p.username, p.display_name, trim(p.country_code) as country_code,
               p.mbti, p.gender, h.created_at
        from public.hey_likes h
        join public.profiles p on p.id = h.sender_id
        where h.receiver_id = $1
          and p.is_banned = false
        order by h.created_at desc
        limit 50
        "#,
    )
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    let total = rows.len();
    let items: Vec<Value> = rows
        .into_iter()
        .map(|r| {
            if is_vip {
                json!({
                    "user_id": r.sender_id,
                    "display_name": if r.display_name.is_empty() { r.username } else { r.display_name },
                    "country_code": r.country_code,
                    "mbti": r.mbti,
                    "gender": r.gender,
                    "blurred": false,
                    "created_at": r.created_at,
                })
            } else {
                json!({
                    "user_id": r.sender_id,
                    "display_name": "Secret Admirer",
                    "country_code": r.country_code,
                    "mbti": r.mbti,
                    "gender": r.gender,
                    "blurred": true,
                    "created_at": r.created_at,
                })
            }
        })
        .collect();

    Ok(Json(json!({
        "is_vip": is_vip,
        "total": total,
        "users": items
    })))
}

/// Daily Check-In: awards +25 Otter Coins once per day!
pub async fn daily_checkin(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    let updated: Option<i32> = sqlx::query_scalar(
        r#"
        update public.profiles
        set otter_coins = otter_coins + 25,
            last_checkin_date = current_date
        where id = $1
          and (last_checkin_date is null or last_checkin_date < current_date)
        returning otter_coins
        "#,
    )
    .bind(auth.user_id)
    .fetch_optional(&state.db)
    .await?;

    if let Some(coins) = updated {
        Ok(Json(json!({
            "claimed": true,
            "reward": 25,
            "otter_coins": coins
        })))
    } else {
        let coins: i32 = sqlx::query_scalar("select otter_coins from public.profiles where id = $1")
            .bind(auth.user_id)
            .fetch_one(&state.db)
            .await?;
        Ok(Json(json!({
            "claimed": false,
            "reward": 0,
            "otter_coins": coins,
            "message": "Already checked in today!"
        })))
    }
}

/// Omi "Turbo" Profile Boost (pins profile to top of Browse for 1 hour; costs 30 Otter Coins, free for VIP)
pub async fn activate_boost(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    let (is_vip, coins): (bool, i32) =
        sqlx::query_as("select is_vip, otter_coins from public.profiles where id = $1")
            .bind(auth.user_id)
            .fetch_one(&state.db)
            .await?;

    if !is_vip && coins < 30 {
        return Err(AppError::BadRequest(
            "Butuh 30 Otter Coins untuk Boost (klaim Daily Check-In atau main Catch Otter!).".to_string(),
        ));
    }

    let (until, new_coins): (DateTime<Utc>, i32) = sqlx::query_as(
        r#"
        update public.profiles
        set boosted_until = now() + interval '1 hour',
            otter_coins = case when is_vip then otter_coins else otter_coins - 30 end,
            last_seen_at = now()
        where id = $1
        returning boosted_until, otter_coins
        "#,
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "boosted": true,
        "boosted_until": until,
        "otter_coins": new_coins
    })))
}

#[derive(Debug, Deserialize)]
pub struct SubmitQuizRequest {
    pub answers: Vec<QuizAnswerInput>,
}

#[derive(Debug, Deserialize)]
pub struct QuizAnswerInput {
    pub question_id: String,
    pub answer_index: i16,
}

/// Omi Daily Love-Style & Compatibility Quiz
pub async fn get_daily_quiz(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    let love_style: String =
        sqlx::query_scalar("select love_style from public.profiles where id = $1")
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?
            .unwrap_or_default();

    let questions = json!([
        {
            "id": "q1_weekend",
            "question": "Ideal weekend hangout?",
            "options": [
                "Cozy coffee & deep talk",
                "Spontaneous road trip",
                "Playing mini-games together",
                "Quiet movie night"
            ]
        },
        {
            "id": "q2_chat_style",
            "question": "Your chat vibe?",
            "options": [
                "Instant replies & voice calls",
                "Memes & funny jokes",
                "Long thoughtful messages",
                "Short & sweet check-ins"
            ]
        },
        {
            "id": "q3_spark",
            "question": "What sparks a connection fastest?",
            "options": [
                "Warm voice on Telepath",
                "Same sense of humor",
                "Shared hobbies & MBTI match",
                "Honesty & kindness"
            ]
        }
    ]);

    Ok(Json(json!({
        "love_style": love_style,
        "questions": questions
    })))
}

pub async fn submit_daily_quiz(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<SubmitQuizRequest>,
) -> AppResult<Json<Value>> {
    let mut sum: i32 = 0;
    for a in &req.answers {
        let idx = a.answer_index.clamp(0, 3);
        sum += idx as i32;
        let _ = sqlx::query(
            r#"
            insert into public.daily_quiz_answers (user_id, question_id, answer_index)
            values ($1, $2, $3)
            on conflict (user_id, quiz_date, question_id)
            do update set answer_index = excluded.answer_index
            "#,
        )
        .bind(auth.user_id)
        .bind(&a.question_id)
        .bind(idx)
        .execute(&state.db)
        .await;
    }

    let style = match sum % 4 {
        0 => "Romantic Otter",
        1 => "Spontaneous Explorer",
        2 => "Playful Soulmate",
        _ => "Deep Thinker",
    };

    let _ = sqlx::query("update public.profiles set love_style = $2 where id = $1")
        .bind(auth.user_id)
        .bind(style)
        .execute(&state.db)
        .await;

    Ok(Json(json!({
        "love_style": style,
        "saved": true
    })))
}
