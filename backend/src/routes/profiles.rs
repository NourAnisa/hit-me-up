use axum::{
    Json,
    extract::{Query, State},
    http::StatusCode,
};
use serde_json::{Value, json};

use crate::{
    auth::AuthUser,
    error::{AppError, AppResult},
    models::{DiscoverQuery, Profile, UpdateProfileRequest},
    state::AppState,
};

async fn ensure_profile_exists(db: &sqlx::PgPool, user_id: uuid::Uuid) -> Result<(), sqlx::Error> {
    let fallback = format!("user_{}", &user_id.simple().to_string()[..10]);
    sqlx::query(
        r#"
        insert into public.profiles (id, username, display_name)
        values ($1, $2, $2)
        on conflict (id) do nothing
        "#,
    )
    .bind(user_id)
    .bind(&fallback)
    .execute(db)
    .await?;
    Ok(())
}

pub async fn get_me(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Profile>> {
    ensure_profile_exists(&state.db, auth.user_id).await?;
    let profile = sqlx::query_as::<_, Profile>(
        r#"
        select id, username, display_name, bio, trim(country_code) as country_code,
               avatar_url, gender, mbti, hey_count, otter_coins, is_vip, love_style, boosted_until,
               notifications_enabled, is_banned, last_seen_at, created_at
        from public.profiles
        where id = $1
        "#,
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(profile))
}

pub async fn update_me(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpdateProfileRequest>,
) -> AppResult<Json<Profile>> {
    ensure_profile_exists(&state.db, auth.user_id).await?;
    if let Some(ref cc) = req.country_code {
        if cc.len() != 2 {
            return Err(AppError::BadRequest("country_code must be ISO-2 (e.g. ID, US, JP)".to_string()));
        }
    }

    if let Some(ref g) = req.gender {
        if !matches!(g.as_str(), "male" | "female" | "other" | "unspecified") {
            return Err(AppError::BadRequest("Invalid gender value".to_string()));
        }
    }
    if let Some(ref m) = req.mbti {
        if m.len() > 4 {
            return Err(AppError::BadRequest("MBTI must be at most 4 characters".to_string()));
        }
    }

    let profile = sqlx::query_as::<_, Profile>(
        r#"
        update public.profiles
        set username = coalesce($2, username),
            display_name = coalesce($3, display_name),
            bio = coalesce($4, bio),
            country_code = coalesce(upper($5), country_code),
            avatar_url = coalesce($6, avatar_url),
            gender = coalesce($7, gender),
            mbti = coalesce(upper($8), mbti),
            love_style = coalesce($9, love_style),
            push_token = coalesce($10, push_token),
            notifications_enabled = coalesce($11, notifications_enabled),
            last_seen_at = now()
        where id = $1
        returning id, username, display_name, bio, trim(country_code) as country_code,
                  avatar_url, gender, mbti, hey_count, otter_coins, is_vip, love_style, boosted_until,
                  notifications_enabled, is_banned, last_seen_at, created_at
        "#,
    )
    .bind(auth.user_id)
    .bind(req.username)
    .bind(req.display_name)
    .bind(req.bio)
    .bind(req.country_code)
    .bind(req.avatar_url)
    .bind(req.gender)
    .bind(req.mbti)
    .bind(req.love_style)
    .bind(req.push_token)
    .bind(req.notifications_enabled)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(profile))
}

/// Required by Apple App Store Guideline 5.1.1(v) & Google Play Data Deletion policy
pub async fn delete_me(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<(StatusCode, Json<Value>)> {
    // Delete profile & cascaded conversations/messages/scores
    sqlx::query("delete from public.profiles where id = $1")
        .bind(auth.user_id)
        .execute(&state.db)
        .await?;

    state.hub.remove(&auth.user_id);

    Ok((
        StatusCode::OK,
        Json(json!({ "deleted": true, "user_id": auth.user_id })),
    ))
}

/// Discover users (replaces Hit Me Up main user list), excluding banned and blocked users
pub async fn discover_users(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(query): Query<DiscoverQuery>,
) -> AppResult<Json<Vec<Value>>> {
    let limit = query.limit.unwrap_or(30).clamp(1, 100);
    let country = query.country.filter(|s| !s.is_empty()).map(|c| c.to_uppercase());
    let gender = query.gender.filter(|s| !s.is_empty());
    let mbti = query.mbti.filter(|s| !s.is_empty()).map(|m| m.to_uppercase());
    let online_only = query.online_only.unwrap_or(false);

    let profiles = sqlx::query_as::<_, Profile>(
        r#"
        select p.id, p.username, p.display_name, p.bio, trim(p.country_code) as country_code,
               p.avatar_url, p.gender, p.mbti, p.hey_count, p.otter_coins, p.is_vip, p.love_style, p.boosted_until,
               p.notifications_enabled, p.is_banned, p.last_seen_at, p.created_at
        from public.profiles p
        where p.id <> $1
          and p.is_banned = false
          and ($2::text is null or trim(p.country_code) = $2)
          and ($3::text is null or p.gender = $3)
          and ($4::text is null or p.mbti = $4)
          and not exists (
              select 1 from public.blocked_users b
              where (b.blocker_id = $1 and b.blocked_id = p.id)
                 or (b.blocker_id = p.id and b.blocked_id = $1)
          )
        order by (p.boosted_until is not null and p.boosted_until > now()) desc, p.last_seen_at desc
        limit $5
        "#,
    )
    .bind(auth.user_id)
    .bind(country)
    .bind(gender)
    .bind(mbti)
    .bind(limit)
    .fetch_all(&state.db)
    .await?;

    let enriched: Vec<Value> = profiles
        .into_iter()
        .filter_map(|p| {
            let online = state.is_online(p.id);
            if online_only && !online {
                return None;
            }
            Some(json!({
                "profile": p,
                "online": online
            }))
        })
        .collect();

    Ok(Json(enriched))
}
