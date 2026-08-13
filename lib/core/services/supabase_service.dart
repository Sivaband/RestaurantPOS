import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;

  /// Convenience accessor for the auth client
  static GoTrueClient get auth => client.auth;

  /// Adds any common helpers you need here (e.g., user, signOut, etc.)
  static User? get currentUser => auth.currentUser;

  static Future<void> signOut() => auth.signOut();
}
