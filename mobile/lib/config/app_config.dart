class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://llwlwuksyatsnnrqkprl.supabase.co',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imxsd2x3dWtzeWF0c25ucnFrcHJsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTcxOTk2OTUsImV4cCI6MjExMjc3NTY5NX0.umt81q0q_XIqb7zzDJa4z2mWyiqArOICdXNELC6RCLM',
  );
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://hit-me-up-t7yt.onrender.com',
  );
  static const wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://hit-me-up-t7yt.onrender.com',
  );
}
