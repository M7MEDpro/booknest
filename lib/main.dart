import 'package:booknest/app/booknest_app.dart';
import 'package:booknest/data/services/supabase_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Production entry point for the BookNest application.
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

  runApp(const ProviderScope(child: BookNestApp()));
}
