use sqlx::PgPool;
use uuid::Uuid;

/// Lightweight async push notification dispatcher (FCM / custom push relay).
/// Never blocks chat/call delivery; safely no-ops if PUSH_WEBHOOK_URL is not configured.
pub fn notify_user_async(
    db: PgPool,
    target_user_id: Uuid,
    title: String,
    body: String,
    event_type: &'static str,
) {
    let Ok(webhook_url) = std::env::var("PUSH_WEBHOOK_URL") else {
        return;
    };
    if webhook_url.trim().is_empty() {
        return;
    }

    tokio::spawn(async move {
        let token_res: Result<Option<String>, _> =
            sqlx::query_scalar("select push_token from public.profiles where id = $1 and notifications_enabled = true")
                .bind(target_user_id)
                .fetch_optional(&db)
                .await
                .map(|opt| opt.flatten());

        if let Ok(Some(push_token)) = token_res {
            if !push_token.trim().is_empty() {
                let client = reqwest::Client::new();
                let payload = serde_json::json!({
                    "token": push_token,
                    "title": title,
                    "body": body,
                    "type": event_type,
                });
                let _ = client.post(&webhook_url).json(&payload).send().await;
            }
        }
    });
}
