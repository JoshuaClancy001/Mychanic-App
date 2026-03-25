class VinValidationResult {
  final bool isValid;
  final String? error;
  final VinValidationLevel level;

  const VinValidationResult({
    required this.isValid,
    this.error,
    this.level = VinValidationLevel.format,
  });

  factory VinValidationResult.valid([VinValidationLevel level = VinValidationLevel.format]) {
    return VinValidationResult(isValid: true, level: level);
  }

  factory VinValidationResult.invalid(String error, [VinValidationLevel level = VinValidationLevel.format]) {
    return VinValidationResult(isValid: false, error: error, level: level);
  }
}

enum VinValidationLevel {
  format,      // Basic format checking
  checkDigit,  // Mathematical validation
  api          // Full API validation
}

class VinValidator {
  // Character values for check digit calculation
  static const Map<String, int> _characterValues = {
    'A': 1, 'B': 2, 'C': 3, 'D': 4, 'E': 5, 'F': 6, 'G': 7, 'H': 8,
    'J': 1, 'K': 2, 'L': 3, 'M': 4, 'N': 5, 'P': 7, 'R': 9, 'S': 2,
    'T': 3, 'U': 4, 'V': 5, 'W': 6, 'X': 7, 'Y': 8, 'Z': 9,
    '0': 0, '1': 1, '2': 2, '3': 3, '4': 4, '5': 5, '6': 6, '7': 7, '8': 8, '9': 9
  };

  // Position weights for check digit calculation
  static const List<int> _positionWeights = [8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2];

  /// Validates VIN format (length, allowed characters)
  static VinValidationResult validateFormat(String vin) {
    if (vin.isEmpty) {
      return VinValidationResult.invalid('VIN is required');
    }

    if (vin.length < 17) {
      return VinValidationResult.invalid('VIN must be 17 characters (${vin.length}/17)');
    }

    if (vin.length > 17) {
      return VinValidationResult.invalid('VIN must be exactly 17 characters');
    }

    // Check for invalid characters (I, O, Q are not allowed in VINs)
    if (RegExp(r'[IOQ]').hasMatch(vin.toUpperCase())) {
      return VinValidationResult.invalid('VIN cannot contain letters I, O, or Q');
    }

    // Check for valid characters only (alphanumeric, no spaces)
    if (!RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(vin.toUpperCase())) {
      return VinValidationResult.invalid('VIN contains invalid characters');
    }

    return VinValidationResult.valid(VinValidationLevel.format);
  }

  /// Validates VIN using check digit algorithm (9th position)
  static VinValidationResult validateCheckDigit(String vin) {
    // First validate format
    final formatResult = validateFormat(vin);
    if (!formatResult.isValid) {
      return formatResult;
    }

    final vinUpper = vin.toUpperCase();
    int sum = 0;

    // Calculate weighted sum (skip position 8 - the check digit)
    for (int i = 0; i < 17; i++) {
      if (i == 8) continue; // Skip check digit position

      final char = vinUpper[i];
      final value = _characterValues[char];
      
      if (value == null) {
        return VinValidationResult.invalid('Invalid character: $char');
      }

      sum += value * _positionWeights[i];
    }

    // Calculate expected check digit
    final remainder = sum % 11;
    final expectedCheckDigit = remainder == 10 ? 'X' : remainder.toString();
    final actualCheckDigit = vinUpper[8];

    if (actualCheckDigit != expectedCheckDigit) {
      return VinValidationResult.invalid(
        'Invalid check digit: expected $expectedCheckDigit, got $actualCheckDigit'
      );
    }

    return VinValidationResult.valid(VinValidationLevel.checkDigit);
  }

  /// Extract basic information from VIN without API call
  static VinBasicInfo extractBasicInfo(String vin) {
    if (vin.length != 17) {
      return VinBasicInfo.empty();
    }

    final vinUpper = vin.toUpperCase();
    
    return VinBasicInfo(
      wmi: vinUpper.substring(0, 3),           // World Manufacturer Identifier
      vds: vinUpper.substring(3, 9),           // Vehicle Descriptor Section  
      vis: vinUpper.substring(9, 17),          // Vehicle Identifier Section
      modelYear: int.tryParse(vinUpper[9]), // Position 10 (index 9)
      plantCode: vinUpper[10],                 // Manufacturing plant
      countryCode: _decodeCountryCode(vinUpper[0]),
      manufacturerHint: _getManufacturerHint(vinUpper.substring(0, 3)),
    );
  }

  /// Decode model year from VIN position 10
  static String? _decodeModelYear(String yearCode) {
    // Model year encoding (30-year cycle)
    // First cycle: 1980-2009, Second cycle: 2010-2039
    const baseCycleYears = {
      'A': 1980, 'B': 1981, 'C': 1982, 'D': 1983, 'E': 1984, 'F': 1985, 'G': 1986, 'H': 1987,
      'J': 1988, 'K': 1989, 'L': 1990, 'M': 1991, 'N': 1992, 'P': 1993, 'R': 1994, 'S': 1995,
      'T': 1996, 'V': 1997, 'W': 1998, 'X': 1999, 'Y': 2000, '1': 2001, '2': 2002, '3': 2003,
      '4': 2004, '5': 2005, '6': 2006, '7': 2007, '8': 2008, '9': 2009,
    };

    final baseYear = baseCycleYears[yearCode];
    if (baseYear == null) return null;
    
    // If base year is before 1994, assume it's from the second cycle (add 30 years)
    // This handles the VIN standard that started in 1981
    if (baseYear < 1994) {
      return (baseYear + 30).toString();
    }
    
    return baseYear.toString();
  }

  /// Get country from first character
  static String _decodeCountryCode(String firstChar) {
    if (RegExp(r'[1-5]').hasMatch(firstChar)) return 'United States';
    if (RegExp(r'[6-7]').hasMatch(firstChar)) return 'Canada';
    if (RegExp(r'[8-9]').hasMatch(firstChar)) return 'Mexico';
    if (RegExp(r'[A-H]').hasMatch(firstChar)) return 'Africa';
    if (RegExp(r'[J-R]').hasMatch(firstChar)) return 'Asia';
    if (RegExp(r'[S-Z]').hasMatch(firstChar)) return 'Europe';
    return 'Unknown';
  }

  /// Get manufacturer hint from WMI
  static String? _getManufacturerHint(String wmi) {
    // Common WMI codes (World Manufacturer Identifier)
    const wmiCodes = {
      '1HG': 'Honda',
      '1G1': 'Chevrolet',
      '1FA': 'Ford',
      '1FT': 'Ford Truck',
      '1GM': 'General Motors',
      '1J4': 'Jeep',
      '1ME': 'Mercedes-Benz',
      '2HG': 'Honda',
      '2T1': 'Toyota',
      '3VW': 'Volkswagen',
      '4T1': 'Toyota',
      '5NP': 'Hyundai',
      'JHM': 'Honda',
      'JTD': 'Toyota',
      'KMH': 'Hyundai',
      'WBA': 'BMW',
      'WDB': 'Mercedes-Benz',
      'WVW': 'Volkswagen',
    };

    return wmiCodes[wmi];
  }

  /// Format VIN for display (groups of characters)
  static String formatVin(String vin) {
    if (vin.length != 17) return vin;
    
    // Format as: XXX XXX XXX XXXXXXXX
    return '${vin.substring(0, 3)} ${vin.substring(3, 6)} ${vin.substring(6, 9)} ${vin.substring(9)}';
  }

  /// Clean VIN input (remove spaces, convert to uppercase)
  static String cleanVin(String input) {
    return input.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  }
}

/// Basic VIN information that can be extracted without API call
class VinBasicInfo {
  final String wmi;              // World Manufacturer Identifier (positions 1-3)
  final String vds;              // Vehicle Descriptor Section (positions 4-9)
  final String vis;              // Vehicle Identifier Section (positions 10-17)
  final int? modelYear;          // Decoded from position 10
  final String plantCode;        // Manufacturing plant (position 11)
  final String countryCode;      // Country of manufacture
  final String? manufacturerHint; // Manufacturer hint from WMI

  const VinBasicInfo({
    required this.wmi,
    required this.vds,
    required this.vis,
    this.modelYear,
    required this.plantCode,
    required this.countryCode,
    this.manufacturerHint,
  });

  factory VinBasicInfo.empty() {
    return const VinBasicInfo(
      wmi: '',
      vds: '',
      vis: '',
      plantCode: '',
      countryCode: '',
    );
  }

  bool get hasData => wmi.isNotEmpty;
  
  String get formattedInfo {
    final parts = <String>[];
    
    if (modelYear != null) parts.add('$modelYear');
    if (manufacturerHint != null) parts.add(manufacturerHint!);
    if (countryCode.isNotEmpty) parts.add('($countryCode)');
    
    return parts.join(' ');
  }
}
