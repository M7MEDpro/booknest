import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pre-warms Hive local storage and hydrates any saved reader session before `runApp`
/// so authenticated web/mobile restarts render `/dashboard` on frame 0 without `/login` flash.
Future<({LocalCacheService cache, UserProfile? initialUser})>
bootstrapLocalSession() async {
  final cache = HiveLocalCacheService();

  UserProfile? initialUser;
  final supabaseUser = Supabase.instance.client.auth.currentUser;
  if (supabaseUser != null) {
    initialUser = await cache.getProfile(supabaseUser.id);
    if (initialUser == null) {
      final email = supabaseUser.email ?? '';
      final rawGoal = supabaseUser.userMetadata?['annual_reading_goal'];
      final goal = rawGoal is num ? rawGoal.toInt().clamp(1, 1000) : 24;
      final rawName =
          (supabaseUser.userMetadata?['display_name'] as String?)?.trim() ?? '';
      initialUser = UserProfile(
        userId: supabaseUser.id,
        email: email,
        displayName: rawName.isEmpty ? 'Reader' : rawName,
        annualReadingGoal: goal,
        avatarUrl: '',
        themeMode: 'system',
        createdAt: DateTime.now().toUtc(),
      );
      await cache.saveProfile(initialUser);
    }
    await cache.setActiveUserId(initialUser.userId);
  } else {
    final savedId = await cache.getActiveUserId();
    if (savedId != null && savedId.isNotEmpty) {
      initialUser = await cache.getProfile(savedId);
    }
  }

  return (cache: cache, initialUser: initialUser);
}
