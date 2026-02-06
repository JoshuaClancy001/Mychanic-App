import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/dtc_validator.dart';

/// Current DTC input provider
final dtcInputProvider = StateProvider<String>((ref) => '');

/// Symptoms input provider
final symptomsInputProvider = StateProvider<String>((ref) => '');

/// DTC validation result provider
final dtcValidationProvider = Provider<DtcValidationResult>((ref) {
  final input = ref.watch(dtcInputProvider);
  
  if (input.trim().isEmpty) {
    return DtcValidationResult.valid([]);
  }
  
  return DtcValidator.validateDtcInput(input);
});

/// Parsed DTC results provider (with descriptions)
final dtcParseResultsProvider = Provider<List<DtcParseResult>>((ref) {
  final input = ref.watch(dtcInputProvider);
  return DtcValidator.parseAllDtcs(input);
});

/// Valid DTCs only provider
final validDtcsProvider = Provider<List<String>>((ref) {
  final validation = ref.watch(dtcValidationProvider);
  return validation.validCodes;
});

/// DTC suggestions provider (based on current valid DTCs)
final dtcSuggestionsProvider = Provider<List<String>>((ref) {
  final validDtcs = ref.watch(validDtcsProvider);
  final suggestions = <String>{};
  
  for (final dtc in validDtcs) {
    suggestions.addAll(DtcValidator.getSuggestedRelatedDtcs(dtc));
  }
  
  return suggestions.toList();
});

/// Form validation provider
final dtcFormValidationProvider = Provider<DtcFormValidation>((ref) {
  final dtcValidation = ref.watch(dtcValidationProvider);
  final symptoms = ref.watch(symptomsInputProvider).trim();
  
  final hasValidDtcs = dtcValidation.hasValidCodes;
  final hasSymptoms = symptoms.isNotEmpty;
  final hasInvalidDtcs = dtcValidation.hasInvalidCodes;
  
  return DtcFormValidation(
    isValid: hasSymptoms && !hasInvalidDtcs,
    canProceed: hasSymptoms && !hasInvalidDtcs,
    hasValidDtcs: hasValidDtcs,
    hasSymptoms: hasSymptoms,
    hasInvalidDtcs: hasInvalidDtcs,
    dtcError: dtcValidation.error,
    symptomsError: !hasSymptoms 
        ? 'Please describe the symptoms you\'re experiencing'
        : null,
  );
});

/// DTC state notifier for complex state management
class DtcStateNotifier extends StateNotifier<DtcState> {
  DtcStateNotifier() : super(DtcState.initial());

  void updateDtcInput(String input) {
    final cleanInput = DtcValidator.cleanDtcInput(input);
    final validation = DtcValidator.validateDtcInput(cleanInput);
    
    state = state.copyWith(
      dtcInput: input,
      cleanDtcInput: cleanInput,
      validation: validation,
    );
  }

  void updateSymptoms(String symptoms) {
    state = state.copyWith(symptoms: symptoms);
  }

  void addSuggestedDtc(String dtc) {
    final currentInput = state.dtcInput;
    final newInput = currentInput.isEmpty 
        ? dtc 
        : '$currentInput, $dtc';
    
    updateDtcInput(newInput);
  }

  void removeDtc(String dtcToRemove) {
    final currentDtcs = DtcValidator.parseAllDtcs(state.dtcInput)
        .map((result) => result.code)
        .where((code) => code != dtcToRemove)
        .toList();
    
    updateDtcInput(currentDtcs.join(', '));
  }

  void clearAll() {
    state = DtcState.initial();
  }

  void enableValidation() {
    state = state.copyWith(showValidation: true);
  }

  bool get canProceed {
    return state.symptoms.trim().isNotEmpty &&
           !state.validation.hasInvalidCodes;
  }
}

/// DTC state provider using StateNotifier
final dtcStateProvider = StateNotifierProvider<DtcStateNotifier, DtcState>((ref) {
  return DtcStateNotifier();
});

/// DTC state class
class DtcState {
  final String dtcInput;
  final String cleanDtcInput;
  final String symptoms;
  final DtcValidationResult validation;
  final bool showValidation;

  const DtcState({
    required this.dtcInput,
    required this.cleanDtcInput,
    required this.symptoms,
    required this.validation,
    this.showValidation = false,
  });

  factory DtcState.initial() {
    return const DtcState(
      dtcInput: '',
      cleanDtcInput: '',
      symptoms: '',
      validation: DtcValidationResult(
        isValid: true,
        validCodes: [],
        invalidCodes: [],
      ),
      showValidation: false,
    );
  }

  DtcState copyWith({
    String? dtcInput,
    String? cleanDtcInput,
    String? symptoms,
    DtcValidationResult? validation,
    bool? showValidation,
  }) {
    return DtcState(
      dtcInput: dtcInput ?? this.dtcInput,
      cleanDtcInput: cleanDtcInput ?? this.cleanDtcInput,
      symptoms: symptoms ?? this.symptoms,
      validation: validation ?? this.validation,
      showValidation: showValidation ?? this.showValidation,
    );
  }

  List<DtcParseResult> get parseResults => 
      DtcValidator.parseAllDtcs(dtcInput);
  
  List<String> get validDtcs => validation.validCodes;
  
  bool get hasValidDtcs => validation.hasValidCodes;
  bool get hasInvalidDtcs => validation.invalidCodes.isNotEmpty;
  bool get hasSymptoms => symptoms.trim().isNotEmpty;
  
  bool get canProceed => 
      hasSymptoms && !hasInvalidDtcs;
}

/// Form validation result
class DtcFormValidation {
  final bool isValid;
  final bool canProceed;
  final bool hasValidDtcs;
  final bool hasSymptoms;
  final bool hasInvalidDtcs;
  final String? dtcError;
  final String? symptomsError;

  const DtcFormValidation({
    required this.isValid,
    required this.canProceed,
    required this.hasValidDtcs,
    required this.hasSymptoms,
    required this.hasInvalidDtcs,
    this.dtcError,
    this.symptomsError,
  });

  String? get primaryError => dtcError ?? symptomsError;
  
  bool get showDtcError => dtcError != null;
  bool get showSymptomsError => symptomsError != null;
}
