import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  // Твои ключи из личного кабинета Supabase
  static const String url = 'https://pzscwchgpcjzkmcuosio.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InB6c2N3Y2hncGNqemttY3Vvc2lvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODQzMTI3MzAsImV4cCI6MjA5OTg4ODczMH0.yjPMqIDLFTppQNvsjjCrjPwJnpbobNg09XNVXSFO1hg';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: url,
      anonKey: anonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
