use std::env;

#[derive(Clone, Debug)]
pub struct Config {
    pub host: String,
    pub port: u16,
    pub database_url: String,
    pub supabase_jwt_secret: String,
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
        let supabase_jwt_secret = env::var("SUPABASE_JWT_SECRET")
            .map_err(|_| "SUPABASE_JWT_SECRET must be set".to_string())?;

        Ok(Self {
            host,
            port,
            database_url,
            supabase_jwt_secret,
        })
    }
}
