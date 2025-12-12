import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  User? get currentUser => _supabase.auth.currentUser;

  // Helper to get display name or email part
  String get userName {
    final user = currentUser;
    if (user == null) return '';
    // If metadata has 'full_name' or 'name', use it.
    // Otherwise fallback to email username.
    final metadata = user.userMetadata;
    if (metadata != null && metadata.containsKey('name')) {
      return metadata['name'];
    }
    if (user.email != null) {
      return user.email!.split('@')[0];
    }
    return 'User';
  }

  Future<void> signIn(String email, String password) async {
    _isLoading = true;
    notifyListeners();

    try {
      await _supabase.auth.signInWithPassword(email: email, password: password);
    } catch (e) {
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
    notifyListeners();
  }
}
