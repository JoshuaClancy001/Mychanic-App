class InviteCode {
  final String id;
  final String code;
  final String codeType;
  final int? maxUses;
  final int usesCount;
  final bool isActive;
  final DateTime? expiresAt;
  final String? assignedShopName;
  final String? notes;
  final DateTime createdAt;

  const InviteCode({
    required this.id,
    required this.code,
    required this.codeType,
    this.maxUses,
    required this.usesCount,
    required this.isActive,
    this.expiresAt,
    this.assignedShopName,
    this.notes,
    required this.createdAt,
  });

  bool get isExpired => expiresAt != null && expiresAt!.isBefore(DateTime.now());
  
  bool get hasReachedMaxUses => maxUses != null && usesCount >= maxUses!;
  
  bool get isValid => isActive && !isExpired && !hasReachedMaxUses;

  factory InviteCode.fromJson(Map<String, dynamic> json) {
    return InviteCode(
      id: json['id'] as String,
      code: json['code'] as String,
      codeType: json['code_type'] as String,
      maxUses: json['max_uses'] as int?,
      usesCount: json['uses_count'] as int? ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      expiresAt: json['expires_at'] != null 
          ? DateTime.parse(json['expires_at'] as String)
          : null,
      assignedShopName: json['assigned_shop_name'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'code_type': codeType,
      'max_uses': maxUses,
      'uses_count': usesCount,
      'is_active': isActive,
      'expires_at': expiresAt?.toIso8601String(),
      'assigned_shop_name': assignedShopName,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'InviteCode(code: $code, valid: $isValid, uses: $usesCount/$maxUses)';
  }
}

class InviteCodeValidation {
  final bool isValid;
  final String? codeId;
  final String? errorMessage;

  const InviteCodeValidation({
    required this.isValid,
    this.codeId,
    this.errorMessage,
  });

  factory InviteCodeValidation.fromJson(Map<String, dynamic> json) {
    return InviteCodeValidation(
      isValid: json['is_valid'] as bool,
      codeId: json['code_id'] as String?,
      errorMessage: json['error_message'] as String?,
    );
  }

  @override
  String toString() {
    return 'InviteCodeValidation(valid: $isValid, error: $errorMessage)';
  }
}

