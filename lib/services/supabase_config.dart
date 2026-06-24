/// ============================================================
/// SUPABASE CONFIG
/// ============================================================
/// INSTRUCCIONES:
/// 1. Ve a https://supabase.com y crea un proyecto gratis.
/// 2. En "Project Settings > API", copia tu URL y anon key.
/// 3. Reemplaza los valores de abajo con los tuyos.
/// 4. En Supabase SQL Editor, ejecuta el script SQL de
///    SUPABASE_SETUP.sql que viene junto con este proyecto.
///
/// IMPORTANTE: Si NO configuras estas credenciales, la app
/// arrancará igualmente en "modo local" (solo SQLite, sin
/// sincronización en la nube). YA NO se queda en pantalla
/// blanca como antes.
/// ============================================================

class SupabaseConfig {
  // ⚠️  REEMPLAZA ESTOS VALORES CON LOS DE TU PROYECTO SUPABASE
  static const String supabaseUrl = 'https://tohooxormpdtyflupkvs.supabase.co/rest/v1/';
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRvaG9veG9ybXBkdHlmbHVwa3ZzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODIyNTI1OTAsImV4cCI6MjA5NzgyODU5MH0.mmTH1GLSHn3NLTIioCH8Ytz4cIqbhz20WmpukEgsZr0';

  /// Retorna true si las credenciales son los valores placeholder por defecto.
  /// Cuando es true, la app NO inicializa Supabase y funciona solo local.
  static bool get sonPlaceholders =>
      supabaseUrl.contains('TU_PROJECT_ID') ||
      supabaseAnonKey == 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRvaG9veG9ybXBkdHlmbHVwa3ZzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODIyNTI1OTAsImV4cCI6MjA5NzgyODU5MH0.mmTH1GLSHn3NLTIioCH8Ytz4cIqbhz20WmpukEgsZr0' ||
      supabaseUrl.trim().isEmpty ||
      supabaseAnonKey.trim().isEmpty;
}
