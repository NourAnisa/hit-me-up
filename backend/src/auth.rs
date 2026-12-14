use std::sync::Arc;

use axum::{
    extract::FromRequestParts,
    http::{header::AUTHORIZATION, request::Parts},
};
use jsonwebtoken::{Algorithm, DecodingKey, Validation, decode, decode_header};
use serde::Deserialize;
use uuid::Uuid;

use crate::{error::AppError, state::AppState};

#[derive(Debug, Deserialize)]
struct SupabaseClaims {
    sub: String,
    #[allow(dead_code)]
    exp: usize,
}

#[derive(Debug, Deserialize)]
struct JwksResponse {
    keys: Vec<JwkKey>,
}

#[derive(Debug, Deserialize, Clone)]
pub struct JwkKey {
    pub kid: Option<String>,
    pub kty: String,
    pub crv: Option<String>,
    pub x: Option<String>,
    pub y: Option<String>,
}

#[derive(Debug, Clone, Copy)]
pub struct AuthUser {
    pub user_id: Uuid,
}

pub async fn fetch_supabase_jwks(supabase_url: &str) -> Vec<JwkKey> {
    let url = format!("{supabase_url}/auth/v1/.well-known/jwks.json");
    match reqwest::get(&url).await {
        Ok(resp) => match resp.json::<JwksResponse>().await {
            Ok(jwks) => {
                tracing::info!(count = jwks.keys.len(), "Loaded Supabase JWKS keys");
                jwks.keys
            }
            Err(e) => {
                tracing::warn!(error = ?e, "Failed to parse Supabase JWKS");
                Vec::new()
            }
        },
        Err(e) => {
            tracing::warn!(error = ?e, "Failed to fetch Supabase JWKS");
            Vec::new()
        }
    }
}

pub fn verify_supabase_token(
    token: &str,
    jwks: &[JwkKey],
    hs256_secret: Option<&str>,
) -> Result<Uuid, AppError> {
    let header = decode_header(token)
        .map_err(|e| AppError::Unauthorized(format!("Invalid JWT header: {e}")))?;

    let claims = match header.alg {
        Algorithm::ES256 => {
            let mut validation = Validation::new(Algorithm::ES256);
            validation.validate_aud = false;

            let matching = jwks.iter().find(|k| {
                k.kty == "EC"
                    && k.crv.as_deref() == Some("P-256")
                    && (header.kid.is_none() || k.kid == header.kid)
            });

            let key = matching.ok_or_else(|| {
                AppError::Unauthorized("Matching ES256 JWKS key not found".to_string())
            })?;

            let (Some(x), Some(y)) = (key.x.as_deref(), key.y.as_deref()) else {
                return Err(AppError::Unauthorized("Malformed EC JWKS key".to_string()));
            };

            let dec_key = DecodingKey::from_ec_components(x, y)
                .map_err(|e| AppError::Unauthorized(format!("Invalid EC key: {e}")))?;

            decode::<SupabaseClaims>(token, &dec_key, &validation)
                .map_err(|e| AppError::Unauthorized(format!("Invalid ES256 token: {e}")))?
                .claims
        }
        Algorithm::HS256 => {
            let secret = hs256_secret.ok_or_else(|| {
                AppError::Unauthorized("HS256 secret not configured on server".to_string())
            })?;
            let mut validation = Validation::new(Algorithm::HS256);
            validation.validate_aud = false;

            decode::<SupabaseClaims>(
                token,
                &DecodingKey::from_secret(secret.as_bytes()),
                &validation,
            )
            .map_err(|e| AppError::Unauthorized(format!("Invalid HS256 token: {e}")))?
            .claims
        }
        other => {
            return Err(AppError::Unauthorized(format!(
                "Unsupported JWT algorithm: {other:?}"
            )));
        }
    };

    Uuid::parse_str(&claims.sub)
        .map_err(|_| AppError::Unauthorized("Invalid user UUID in token".to_string()))
}

impl FromRequestParts<AppState> for AuthUser {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let auth_header = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .ok_or_else(|| AppError::Unauthorized("Missing Authorization header".to_string()))?;

        let token = auth_header
            .strip_prefix("Bearer ")
            .ok_or_else(|| AppError::Unauthorized("Expected Bearer token".to_string()))?;

        let jwks: Arc<Vec<JwkKey>> = state.jwks.clone();
        let user_id = verify_supabase_token(
            token,
            &jwks,
            state.config.supabase_jwt_secret.as_deref(),
        )?;
        Ok(AuthUser { user_id })
    }
}
