enum SessionStatus {
  inProgress,
  completed,
  cancelled;

  String toJson() => name;
  
  static SessionStatus fromJson(String json) {
    // Handle both camelCase and snake_case formats
    try {
      return SessionStatus.values.firstWhere((e) => e.name == json);
    } catch (e) {
      // Try converting snake_case to camelCase
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return SessionStatus.values.firstWhere((e) => e.name == converted);
    }
  }
}

enum StepStatus {
  pending,
  passed,
  failed,
  skipped;

  String toJson() => name;
  
  static StepStatus fromJson(String json) {
    // Handle both camelCase and snake_case formats
    try {
      return StepStatus.values.firstWhere((e) => e.name == json);
    } catch (e) {
      // Try converting snake_case to camelCase
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return StepStatus.values.firstWhere((e) => e.name == converted);
    }
  }
}

enum FeedbackType {
  notHelpful,
  helpful,
  veryHelpful;

  String toJson() => name;
  
  static FeedbackType fromJson(String json) {
    try {
      return FeedbackType.values.firstWhere((e) => e.name == json);
    } catch (e) {
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return FeedbackType.values.firstWhere((e) => e.name == converted);
    }
  }
}

enum SyncStatus {
  synced,
  pendingSync,
  syncFailed,
  localOnly;

  String toJson() => name;
  
  static SyncStatus fromJson(String json) {
    try {
      return SyncStatus.values.firstWhere((e) => e.name == json);
    } catch (e) {
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return SyncStatus.values.firstWhere((e) => e.name == converted);
    }
  }
}

// Authentication Enums
enum UserRole {
  admin,
  manager,
  technician;

  String toJson() => name;
  
  static UserRole fromJson(String json) {
    try {
      return UserRole.values.firstWhere((e) => e.name == json);
    } catch (e) {
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return UserRole.values.firstWhere((e) => e.name == converted);
    }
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
        return ['view_sessions', 'create_sessions', 'manage_users', 'view_analytics'];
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
    try {
      return AuthStatus.values.firstWhere((e) => e.name == json);
    } catch (e) {
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return AuthStatus.values.firstWhere((e) => e.name == converted);
    }
  }
}

enum ShopStatus {
  active,
  inactive,
  suspended,
  pending;

  String toJson() => name;
  
  static ShopStatus fromJson(String json) {
    try {
      return ShopStatus.values.firstWhere((e) => e.name == json);
    } catch (e) {
      final converted = json
          .split('_')
          .asMap()
          .entries
          .map((entry) {
            if (entry.key == 0) return entry.value;
            return entry.value[0].toUpperCase() + entry.value.substring(1);
          })
          .join();
      return ShopStatus.values.firstWhere((e) => e.name == converted);
    }
  }
}
