use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use sqlx::FromRow;
use uuid::Uuid;

#[derive(Debug, Serialize, FromRow)]
pub struct Profile {
    pub id: Uuid,
    pub username: String,
    pub display_name: String,
    pub bio: String,
    pub country_code: String,
    pub avatar_url: Option<String>,
    pub gender: String,
    pub mbti: String,
    pub hey_count: i32,
    pub otter_coins: i32,
    pub is_vip: bool,
    pub love_style: String,
    pub boosted_until: Option<DateTime<Utc>>,
    pub notifications_enabled: bool,
    pub is_banned: bool,
    pub last_seen_at: DateTime<Utc>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct UpdateProfileRequest {
    pub username: Option<String>,
    pub display_name: Option<String>,
    pub bio: Option<String>,
    pub country_code: Option<String>,
    pub avatar_url: Option<String>,
    pub gender: Option<String>,
    pub mbti: Option<String>,
    pub love_style: Option<String>,
    pub push_token: Option<String>,
    pub notifications_enabled: Option<bool>,
}

#[derive(Debug, Deserialize)]
pub struct DiscoverQuery {
    pub country: Option<String>,
    pub gender: Option<String>,
    pub mbti: Option<String>,
    pub online_only: Option<bool>,
    pub limit: Option<i64>,
}

#[derive(Debug, Serialize, FromRow)]
pub struct ConversationSummary {
    pub id: Uuid,
    pub peer_user_id: Uuid,
    pub peer_name: String,
    pub peer_avatar_url: Option<String>,
    pub peer_country: String,
    pub last_message: String,
    pub last_message_type: String,
    pub last_message_at: DateTime<Utc>,
    pub unread_count: i64,
}

#[derive(Debug, Serialize, FromRow)]
pub struct Conversation {
    pub id: Uuid,
    pub user_a: Uuid,
    pub user_b: Uuid,
    pub last_message_at: DateTime<Utc>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct CreateConversationRequest {
    pub peer_user_id: Uuid,
}

#[derive(Debug, Serialize, FromRow)]
pub struct Message {
    pub id: Uuid,
    pub conversation_id: Uuid,
    pub sender_id: Uuid,
    pub message_type: String,
    pub content: String,
    pub image_url: Option<String>,
    pub metadata: Value,
    pub read_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct SendMessageRequest {
    pub message_type: Option<String>,
    pub content: Option<String>,
    pub image_url: Option<String>,
    pub metadata: Option<Value>,
}

#[derive(Debug, Deserialize)]
pub struct PaginationQuery {
    pub limit: Option<i64>,
    pub before: Option<DateTime<Utc>>,
}

#[derive(Debug, Serialize, FromRow)]
pub struct BlockedUser {
    pub blocked_id: Uuid,
    pub username: String,
    pub display_name: String,
    pub avatar_url: Option<String>,
    pub created_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct CreateReportRequest {
    pub reported_user_id: Uuid,
    pub message_id: Option<Uuid>,
    pub reason: String,
    pub details: Option<String>,
}

#[derive(Debug, Serialize, FromRow)]
pub struct GameScore {
    pub id: Uuid,
    pub user_id: Uuid,
    pub conversation_id: Option<Uuid>,
    pub game_type: String,
    pub score: i32,
    pub duration_ms: i32,
    pub played_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct SubmitScoreRequest {
    pub game_type: String,
    pub score: i32,
    pub duration_ms: Option<i32>,
    pub conversation_id: Option<Uuid>,
}

#[derive(Debug, Serialize, FromRow)]
pub struct LeaderboardEntry {
    pub user_id: Uuid,
    pub username: String,
    pub display_name: String,
    pub country_code: String,
    pub avatar_url: Option<String>,
    pub best_score: i32,
}
