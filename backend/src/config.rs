use std::env;

#[derive(Clone, Debug)]
pub struct Config {
    pub host: String,
    pub port: u16,
    pub database_url: String,
    pub supabase_url: String,
    pub supabase_jwt_secret: Option<String>,
}

impl Config {
    pub fn from_env() -> Result<Self, String> {
        let host = env::var("HOST").unwrap_or_else(|_| "0.0.0.0".to_string());
        let port = env::var("PORT")
            .unwrap_or_else(|_| "8080".to_string())
            .parse::<u16>()
            .map_err(|e| format!("Invalid PORT: {e}"))?;
        let database_url = env::var("DATABASE_URL")
            .map_err(|_| "DATABASE_URL must be set (Supabase Postgres connection string)".to_string())?;
        let supabase_url = env::var("SUPABASE_URL")
            .map_err(|_| "SUPABASE_URL must be set (e.g. https://xxx.supabase.co)".to_string())?
            .trim_end_matches('/')
            .to_string();
        let supabase_jwt_secret = env::var("SUPABASE_JWT_SECRET")
            .ok()
            .filter(|s| !s.trim().is_empty());

        Ok(Self {
            host,
            port,
            database_url,
            supabase_url,
            supabase_jwt_secret,
        })
    }
}
