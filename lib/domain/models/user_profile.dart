import 'package:equatable/equatable.dart';

/// Achievement tier awarded based on total completed books.
enum ReadingTierBadge {
  /// Entry tier for readers completing up to four books.
  noviceReader(
    title: 'Novice Reader',
    subtitle: '0–4 completed books',
    minBooks: 0,
  ),

  /// Intermediate tier for readers completing five to fourteen books.
  avidPageTurner(
    title: 'Avid Page-Turner',
    subtitle: '5–14 completed books',
    minBooks: 5,
  ),

  /// Advanced tier for readers completing fifteen to twenty-nine books.
  literaryScholar(
    title: 'Literary Scholar',
    subtitle: '15–29 completed books',
    minBooks: 15,
  ),

  /// Mastery tier for readers completing thirty or more books.
  grandArchivist(
    title: 'Grand Archivist',
    subtitle: '30+ completed books',
    minBooks: 30,
  );

  /// Creates a [ReadingTierBadge] tier definition.
  const ReadingTierBadge({
    required this.title,
    required this.subtitle,
    required this.minBooks,
  });

  /// Display title of the reading tier.
  final String title;

  /// Short threshold description for the tier badge.
  final String subtitle;

  /// Minimum completed book count required to unlock this tier.
  final int minBooks;

  /// Determines the highest [ReadingTierBadge] earned for [completedBooks].
  static ReadingTierBadge fromCompletedCount(int completedBooks) {
    if (completedBooks >= grandArchivist.minBooks) {
      return ReadingTierBadge.grandArchivist;
    }
    if (completedBooks >= literaryScholar.minBooks) {
      return ReadingTierBadge.literaryScholar;
    }
    if (completedBooks >= avidPageTurner.minBooks) {
      return ReadingTierBadge.avidPageTurner;
    }
    return ReadingTierBadge.noviceReader;
  }
}

/// Authenticated reader profile and reading goal preferences.
class UserProfile extends Equatable {
  /// Creates an immutable [UserProfile].
  const UserProfile({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.annualReadingGoal,
    required this.avatarUrl,
    required this.themeMode,
    required this.createdAt,
    this.username = '',
    this.bio = '',
    this.isPublic = true,
  });

  /// Deserializes a [UserProfile] from a Supabase or local JSON [json] map.
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      userId: (json['id'] ?? json['user_id'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      displayName: (json['display_name'] ?? 'Reader') as String,
      annualReadingGoal: (json['annual_reading_goal'] as num?)?.toInt() ?? 24,
      avatarUrl: (json['avatar_url'] ?? '') as String,
      themeMode: (json['theme_mode'] ?? 'system') as String,
      username: (json['username'] ?? '') as String,
      bio: (json['bio'] ?? '') as String,
      isPublic: (json['is_public'] as bool?) ?? true,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '') as String) ??
          DateTime.now().toUtc(),
    );
  }

  /// Unique user identifier matching Supabase Auth `auth.users.id`.
  final String userId;

  /// Registered email address for the reader account.
  final String email;

  /// Public display name shown in dashboard greetings and profile settings.
  final String displayName;

  /// Target number of books the reader aims to complete per year.
  final int annualReadingGoal;

  /// Public CDN URL of the uploaded profile avatar image.
  final String avatarUrl;

  /// Preferred theme setting (`system`, `light`, or `dark`).
  final String themeMode;

  /// Unique public handle used for `/u/<username>` showcase URLs.
  final String username;

  /// Short reader bio displayed on the public reader profile page.
  final String bio;

  /// Whether this reader's library and reviews are publicly viewable.
  final bool isPublic;

  /// Timestamp when the reader profile was created.
  final DateTime createdAt;

  /// Serializes this [UserProfile] into a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'id': userId,
      'email': email,
      'display_name': displayName,
      'annual_reading_goal': annualReadingGoal,
      'avatar_url': avatarUrl,
      'theme_mode': themeMode,
      'username': username,
      'bio': bio,
      'is_public': isPublic,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  /// Returns a copy of this profile with the specified fields replaced.
  UserProfile copyWith({
    String? userId,
    String? email,
    String? displayName,
    int? annualReadingGoal,
    String? avatarUrl,
    String? themeMode,
    String? username,
    String? bio,
    bool? isPublic,
    DateTime? createdAt,
  }) {
    return UserProfile(
      userId: userId ?? this.userId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      annualReadingGoal: annualReadingGoal ?? this.annualReadingGoal,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      themeMode: themeMode ?? this.themeMode,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      isPublic: isPublic ?? this.isPublic,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
    userId,
    email,
    displayName,
    annualReadingGoal,
    avatarUrl,
    themeMode,
    username,
    bio,
    isPublic,
  ];
}
