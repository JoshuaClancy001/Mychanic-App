class DtcValidationResult {
  final bool isValid;
  final List<String> validCodes;
  final List<String> invalidCodes;
  final String? error;

  const DtcValidationResult({
    required this.isValid,
    required this.validCodes,
    required this.invalidCodes,
    this.error,
  });

  factory DtcValidationResult.valid(List<String> validCodes) {
    return DtcValidationResult(
      isValid: true,
      validCodes: validCodes,
      invalidCodes: [],
    );
  }

  factory DtcValidationResult.invalid(String error, {
    List<String>? validCodes,
    List<String>? invalidCodes,
  }) {
    return DtcValidationResult(
      isValid: false,
      validCodes: validCodes ?? [],
      invalidCodes: invalidCodes ?? [],
      error: error,
    );
  }

  factory DtcValidationResult.mixed(
    List<String> validCodes,
    List<String> invalidCodes,
  ) {
    return DtcValidationResult(
      isValid: validCodes.isNotEmpty,
      validCodes: validCodes,
      invalidCodes: invalidCodes,
      error: invalidCodes.isNotEmpty 
          ? 'Some DTC codes are invalid: ${invalidCodes.join(', ')}'
          : null,
    );
  }

  bool get hasValidCodes => validCodes.isNotEmpty;
  bool get hasInvalidCodes => invalidCodes.isNotEmpty;
  int get totalCodes => validCodes.length + invalidCodes.length;
  
  String get summary {
    if (validCodes.isEmpty && invalidCodes.isEmpty) {
      return 'No DTC codes entered';
    }
    if (invalidCodes.isEmpty) {
      return '${validCodes.length} valid DTC code${validCodes.length == 1 ? '' : 's'}';
    }
    if (validCodes.isEmpty) {
      return '${invalidCodes.length} invalid DTC code${invalidCodes.length == 1 ? '' : 's'}';
    }
    return '${validCodes.length} valid, ${invalidCodes.length} invalid';
  }
}

class DtcValidator {
  // Standard DTC pattern: Letter + 4 digits
  static final RegExp _dtcPattern = RegExp(r'^[PCBU][0-9]{4}$');
  
  // Common DTC prefixes and their meanings
  static const Map<String, String> _dtcCategories = {
    'P0': 'Powertrain - Generic',
    'P1': 'Powertrain - Manufacturer',
    'P2': 'Powertrain - Generic',
    'P3': 'Powertrain - Generic',
    'B0': 'Body - Generic',
    'B1': 'Body - Manufacturer',
    'B2': 'Body - Generic',
    'B3': 'Body - Generic',
    'C0': 'Chassis - Generic',
    'C1': 'Chassis - Manufacturer',
    'C2': 'Chassis - Generic',
    'C3': 'Chassis - Generic',
    'U0': 'Network - Generic',
    'U1': 'Network - Manufacturer',
    'U2': 'Network - Generic',
    'U3': 'Network - Generic',
  };

  // Well-known DTC codes with descriptions
  static const Map<String, String> _commonDtcDescriptions = {
    // Engine/Powertrain codes
    'P0300': 'Random/Multiple Cylinder Misfire Detected',
    'P0301': 'Cylinder 1 Misfire Detected',
    'P0302': 'Cylinder 2 Misfire Detected',
    'P0303': 'Cylinder 3 Misfire Detected',
    'P0304': 'Cylinder 4 Misfire Detected',
    'P0305': 'Cylinder 5 Misfire Detected',
    'P0306': 'Cylinder 6 Misfire Detected',
    'P0171': 'System Too Lean (Bank 1)',
    'P0172': 'System Too Rich (Bank 1)',
    'P0174': 'System Too Lean (Bank 2)',
    'P0175': 'System Too Rich (Bank 2)',
    'P0420': 'Catalyst System Efficiency Below Threshold (Bank 1)',
    'P0430': 'Catalyst System Efficiency Below Threshold (Bank 2)',
    'P0440': 'Evaporative Emission Control System Malfunction',
    'P0442': 'Evaporative Emission Control System Leak Detected (Small Leak)',
    'P0455': 'Evaporative Emission Control System Leak Detected (Large Leak)',
    'P0101': 'Mass or Volume Air Flow Circuit Range/Performance Problem',
    'P0113': 'Intake Air Temperature Circuit High Input',
    'P0116': 'Engine Coolant Temperature Circuit Range/Performance Problem',
    'P0128': 'Coolant Thermostat (Coolant Temperature Below Thermostat Regulating Temperature)',
    'P0133': 'O2 Sensor Circuit Slow Response (Bank 1 Sensor 1)',
    'P0141': 'O2 Sensor Heater Circuit Malfunction (Bank 1 Sensor 2)',
    'P0201': 'Injector Circuit Malfunction - Cylinder 1',
    'P0202': 'Injector Circuit Malfunction - Cylinder 2',
    'P0203': 'Injector Circuit Malfunction - Cylinder 3',
    'P0204': 'Injector Circuit Malfunction - Cylinder 4',
    'P0325': 'Knock Sensor 1 Circuit Malfunction',
    'P0340': 'Camshaft Position Sensor Circuit Malfunction',
    'P0351': 'Ignition Coil A Primary/Secondary Circuit Malfunction',
    'P0401': 'Exhaust Gas Recirculation Flow Insufficient Detected',
    'P0506': 'Idle Control System RPM Lower Than Expected',
    'P0507': 'Idle Control System RPM Higher Than Expected',
    
    // Transmission codes
    'P0700': 'Transmission Control System Malfunction',
    'P0715': 'Input/Turbine Speed Sensor Circuit Malfunction',
    'P0720': 'Output Speed Sensor Circuit Malfunction',
    'P0740': 'Torque Converter Clutch Circuit Malfunction',
    
    // Body codes
    'B0001': 'Driver Airbag Circuit Short to Ground',
    'B0010': 'Passenger Airbag Circuit Short to Ground',
    
    // Chassis codes
    'C1200': 'ABS System Malfunction',
    'C1201': 'ABS Wheel Speed Sensor Circuit Malfunction',
    
    // Network codes
    'U0100': 'Lost Communication with ECM/PCM',
    'U0101': 'Lost Communication with TCM',
  };

  /// Parse and validate DTC codes from comma-separated input
  static DtcValidationResult validateDtcInput(String input) {
    if (input.trim().isEmpty) {
      return DtcValidationResult.invalid('DTC codes are required');
    }

    // Split by comma and clean up
    final inputCodes = input
        .split(',')
        .map((code) => code.trim().toUpperCase())
        .where((code) => code.isNotEmpty)
        .toList();

    if (inputCodes.isEmpty) {
      return DtcValidationResult.invalid('DTC codes are required');
    }

    final validCodes = <String>[];
    final invalidCodes = <String>[];

    for (final code in inputCodes) {
      if (isValidDtcFormat(code)) {
        // Avoid duplicates
        if (!validCodes.contains(code)) {
          validCodes.add(code);
        }
      } else {
        invalidCodes.add(code);
      }
    }

    if (validCodes.isEmpty && invalidCodes.isNotEmpty) {
      return DtcValidationResult.invalid(
        'Invalid DTC format. Use format: P/C/B/U followed by 4 digits (e.g., P0301). '
        'Received: ${invalidCodes.join(", ")}',
        invalidCodes: invalidCodes,
      );
    }

    if (invalidCodes.isEmpty) {
      return DtcValidationResult.valid(validCodes);
    }

    return DtcValidationResult.mixed(validCodes, invalidCodes);
  }

  /// Validate individual DTC format
  static bool isValidDtcFormat(String dtc) {
    if (dtc.length != 5) return false;
    return _dtcPattern.hasMatch(dtc.toUpperCase());
  }

  /// Get DTC category description
  static String? getDtcCategory(String dtc) {
    if (!isValidDtcFormat(dtc)) return null;
    
    final prefix = dtc.toUpperCase().substring(0, 2);
    return _dtcCategories[prefix];
  }

  /// Get common DTC description
  static String? getDtcDescription(String dtc) {
    return _commonDtcDescriptions[dtc.toUpperCase()];
  }

  /// Get DTC with description for display
  static String getDtcDisplayText(String dtc) {
    final description = getDtcDescription(dtc);
    if (description != null) {
      return '$dtc - $description';
    }
    
    final category = getDtcCategory(dtc);
    if (category != null) {
      return '$dtc - $category';
    }
    
    return dtc;
  }

  /// Clean and format DTC input
  static String cleanDtcInput(String input) {
    return input
        .replaceAll(RegExp(r'\s+'), '')  // Remove all whitespace
        .toUpperCase()                   // Convert to uppercase
        .replaceAll(RegExp(r'[^A-Z0-9,]'), ''); // Keep only letters, numbers, commas
  }

  /// Format DTCs for display (comma-separated with spaces)
  static String formatDtcsForDisplay(List<String> dtcs) {
    return dtcs.join(', ');
  }

  /// Parse DTCs from string to list
  static List<String> parseDtcs(String input) {
    final result = validateDtcInput(input);
    return result.validCodes;
  }

  /// Get all DTCs (valid and invalid) with their status
  static List<DtcParseResult> parseAllDtcs(String input) {
    if (input.trim().isEmpty) return [];

    final inputCodes = input
        .split(',')
        .map((code) => code.trim().toUpperCase())
        .where((code) => code.isNotEmpty)
        .toList();

    return inputCodes.map((code) {
      return DtcParseResult(
        code: code,
        isValid: isValidDtcFormat(code),
        description: getDtcDescription(code),
        category: getDtcCategory(code),
      );
    }).toList();
  }

  /// Check if DTC is likely engine-related
  static bool isEngineRelated(String dtc) {
    return dtc.startsWith('P0') && isValidDtcFormat(dtc);
  }

  /// Check if DTC is transmission-related
  static bool isTransmissionRelated(String dtc) {
    if (!isValidDtcFormat(dtc)) return false;
    
    final code = dtc.toUpperCase();
    return code.startsWith('P07') || // Transmission codes
           ['P0700', 'P0715', 'P0720', 'P0740'].contains(code);
  }

  /// Get suggested related DTCs for common issues
  static List<String> getSuggestedRelatedDtcs(String dtc) {
    final suggestions = <String>[];
    
    // Misfire patterns
    if (dtc.startsWith('P030') && dtc != 'P0300') {
      suggestions.add('P0300'); // Random misfire
    }
    
    // Fuel system patterns
    if (['P0171', 'P0172'].contains(dtc)) {
      suggestions.addAll(['P0174', 'P0175']); // Bank 2 equivalents
    }
    
    // O2 sensor patterns
    if (dtc.startsWith('P013') || dtc.startsWith('P014')) {
      suggestions.addAll(['P0420', 'P0430']); // Related catalyst codes
    }
    
    return suggestions.where((code) => code != dtc).toList();
  }
}

/// Result of parsing a single DTC
class DtcParseResult {
  final String code;
  final bool isValid;
  final String? description;
  final String? category;

  const DtcParseResult({
    required this.code,
    required this.isValid,
    this.description,
    this.category,
  });

  String get displayText {
    if (description != null) {
      return '$code - $description';
    }
    if (category != null) {
      return '$code - $category';
    }
    return code;
  }

  bool get hasDescription => description != null || category != null;
}
