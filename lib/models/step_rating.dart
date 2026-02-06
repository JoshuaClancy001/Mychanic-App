import 'dart:convert';

class StepRating {
  final String stepId;
  final bool? isGoodSuggestion; // true = good, false = bad, null = not rated
  final String notes; // observations, parts needed, etc.
  final DateTime? ratedAt;

  const StepRating({
    required this.stepId,
    this.isGoodSuggestion,
    this.notes = '',
    this.ratedAt,
  });

  StepRating copyWith({
    String? stepId,
    bool? isGoodSuggestion,
    String? notes,
    DateTime? ratedAt,
  }) {
    return StepRating(
      stepId: stepId ?? this.stepId,
      isGoodSuggestion: isGoodSuggestion ?? this.isGoodSuggestion,
      notes: notes ?? this.notes,
      ratedAt: ratedAt ?? this.ratedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'stepId': stepId,
      'isGoodSuggestion': isGoodSuggestion,
      'notes': notes,
      'ratedAt': ratedAt?.millisecondsSinceEpoch,
    };
  }

  factory StepRating.fromMap(Map<String, dynamic> map) {
    return StepRating(
      stepId: map['stepId'] ?? '',
      isGoodSuggestion: map['isGoodSuggestion'],
      notes: map['notes'] ?? '',
      ratedAt: map['ratedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['ratedAt'])
          : null,
    );
  }

  String toJson() => json.encode(toMap());

  factory StepRating.fromJson(String source) =>
      StepRating.fromMap(json.decode(source));

  @override
  String toString() {
    return 'StepRating(stepId: $stepId, isGoodSuggestion: $isGoodSuggestion, notes: $notes, ratedAt: $ratedAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is StepRating &&
        other.stepId == stepId &&
        other.isGoodSuggestion == isGoodSuggestion &&
        other.notes == notes &&
        other.ratedAt == ratedAt;
  }

  @override
  int get hashCode {
    return stepId.hashCode ^
        isGoodSuggestion.hashCode ^
        notes.hashCode ^
        ratedAt.hashCode;
  }
}