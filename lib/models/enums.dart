enum SessionStatus {
  inProgress,
  completed,
  cancelled;

  String toJson() => name;

  static SessionStatus fromJson(String json) {
    return SessionStatus.values.firstWhere((e) => e.name == json);
  }
}

enum NodeType {
  root,
  hypothesisOptions,
  hypothesisSelected,
  test,
  testResult,
  initialQuestions,
  userPrompt,
  aiGeneratedOptions,
  diagnosis;

  String toJsonString() => name;
}

enum StepStatus {
  pending,
  passed,
  failed,
  skipped;

  String toJson() => name;

  static StepStatus fromJson(String json) {
    return StepStatus.values.firstWhere((e) => e.name == json);
  }
}

enum FeedbackType {
  notHelpful,
  helpful,
  veryHelpful;

  String toJson() => name;

  static FeedbackType fromJson(String json) {
    return FeedbackType.values.firstWhere((e) => e.name == json);
  }
}

enum SyncStatus {
  synced,
  pendingSync,
  syncFailed,
  localOnly;

  String toJson() => name;

  static SyncStatus fromJson(String json) {
    return SyncStatus.values.firstWhere((e) => e.name == json);
  }
}

// Authentication Enums
enum UserRole {
  admin,
  manager,
  technician;

  String toJson() => name;

  static UserRole fromJson(String json) {
    return UserRole.values.firstWhere((e) => e.name == json);
  }

  String get displayName {
    switch (this) {
      case UserRole.admin:
        return 'Administrator';
      case UserRole.manager:
        return 'Manager';
      case UserRole.technician:
        return 'Technician';
    }
  }

  List<String> get permissions {
    switch (this) {
      case UserRole.admin:
        return ['all'];
      case UserRole.manager:
        return [
          'view_sessions',
          'create_sessions',
          'manage_users',
          'view_analytics',
        ];
      case UserRole.technician:
        return ['view_sessions', 'create_sessions'];
    }
  }
}

enum AuthStatus {
  unauthenticated,
  authenticated,
  loading,
  error;

  String toJson() => name;

  static AuthStatus fromJson(String json) {
    return AuthStatus.values.firstWhere((e) => e.name == json);
  }
}

enum ShopStatus {
  active,
  inactive,
  suspended,
  pending;

  String toJson() => name;

  static ShopStatus fromJson(String json) {
    return ShopStatus.values.firstWhere((e) => e.name == json);
  }
}
