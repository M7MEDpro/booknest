import 'package:booknest/app/booknest_app.dart';
import 'package:booknest/app/bootstrap_session.dart';
import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/data/services/supabase_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Production web entry point deploying the standalone BookNest Reading Dashboard.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  await Hive.initFlutter();

  if (!SupabaseConfig.isConfigured) {
    throw StateError(
      'Missing Supabase configuration. Pass --dart-define=SUPABASE_URL=... '
      'and --dart-define=SUPABASE_PUBLISHABLE_KEY=... (see .env.example).',
    );
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  final bootstrap = await bootstrapLocalSession();

  runApp(
    ProviderScope(
      overrides: [
        dashboardOnlyModeProvider.overrideWithValue(true),
        localCacheServiceProvider.overrideWithValue(bootstrap.cache),
        initialSessionUserProvider.overrideWithValue(bootstrap.initialUser),
      ],
      child: const BookNestApp(),
    ),
  );
}
