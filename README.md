# BookNest — Personal Reading & Library Management System

Production Flutter & Supabase application built using **MVVM + Clean Architecture**, **Riverpod**, **ScreenUtil**, and **Effective DartDoc (`///`)** API documentation.

## Targets

- **Mobile App (`lib/main.dart`)**: Full 4-tab experience (`Dashboard`, `Library`, `Analytics`, `Profile`) for Android, iOS, and desktop/mobile screens with an adaptive navigation shell, barcode ISBN scanner, cover image uploads, offline Hive cache, and FIFO sync queue.
- **Desktop-First Web Dashboard (`lib/main_dashboard_web.dart`)**: Standalone executive Reading Dashboard tailored for desktop web browsers (`>= 960px` persistent `256px` left sidebar + `1440px` max-width fluid canvas, collapsing gracefully to a compact top bar on narrow viewports).

## Design System & Attribution

The visual language, warm parchment/ink color tokens, 4px nested corner radii, hairline card framing, calm motion curve, and numbers-first KPI hierarchy follow the **Unslop** design methodology:

- **Unslop** by **Damir Sokolovsky** (`@heydamir`, `heydamir/unslop`), licensed under **CC BY 4.0**.

## Architecture & Stack

- **Presentation (MVVM + Riverpod)**:
  - `flutter_riverpod` `Notifier<TState>` ViewModels + immutable `Equatable` states (`AuthViewModel`, `DashboardViewModel`, `LibraryViewModel`, `BookDetailsViewModel`, `AnalyticsViewModel`, `ProfileViewModel`).
  - `go_router` (`StatefulShellRoute.indexedStack` for mobile/full app; `ShellRoute` for standalone web dashboard) with auth route guards.
  - `flutter_screenutil` + `LayoutBuilder` responsive layout.
  - Typography via `google_fonts` (`Newsreader` serif + `Plus Jakarta Sans`) with Warm Parchment light and Deep Ink dark themes meeting WCAG AA contrast.
  - Visualizations and utilities: `fl_chart`, `table_calendar`, `percent_indicator`, `confetti`, `cached_network_image`, `shimmer`, `flutter_rating_bar`, `lucide_icons_flutter`, `mobile_scanner`, `image_picker`.
- **Domain Layer**:
  - Entities: `UserProfile`, `Book`, `Shelf`, `ReadingSession`, `Review`, `BookMetadata`, `ReadingAnalytics`, `ProgressLogResult`, `ShelfStatus`.
  - Use Cases: `LogReadingProgressUseCase` (18-node McCabe Control Flow Graph, `V(G) = 5`), `ComputeReadingAnalyticsUseCase`, `FilterAndSortCatalogUseCase`.
- **Data Layer & Supabase Backend**:
  - Additive SQL migrations in `supabase/migrations/0001_init_booknest_schema.sql` and `supabase/migrations/0002_init_booknest_storage.sql`.
  - PostgreSQL tables (`profiles`, `shelves`, `books`, `book_shelves`, `reading_sessions`, `reviews`) with Row Level Security (`(select auth.uid())`), FK indexes, `private.booknest_handle_new_user()` provisioning trigger, `public.log_reading_progress` ACID RPC, Realtime publication, and `book-covers` / `avatars` Storage buckets.
  - Offline-first Hive local database caching (`hive_ce` + `hive_ce_flutter`, backed by local binary storage on mobile/desktop and IndexedDB on web) with FIFO `pending_sync_queue` replay.

## Configuration (Zero Secrets in Source Control)

Runtime Supabase credentials are injected strictly at build/run time via `--dart-define` or `--dart-define-from-file=.env`. See `.env.example` for required variables:

```env
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_PUBLISHABLE_KEY=your-supabase-publishable-key
```

### Run Mobile App

```sh
flutter run --dart-define-from-file=.env
```

### Build Release Android APK

```sh
flutter build apk --release --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your-supabase-publishable-key
```

### Build & Deploy Standalone Desktop Web Dashboard (Vercel)

```sh
flutter build web --release -t lib/main_dashboard_web.dart --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your-supabase-publishable-key
cp vercel.json build/web/vercel.json
vercel deploy build/web --prod --yes
```

## Verification

```sh
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze --fatal-infos
flutter test
```
