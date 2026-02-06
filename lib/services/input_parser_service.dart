import '../models/vehicle.dart';

/// Service to parse user input and extract vehicle info, DTC codes, symptoms
class InputParserService {
  /// Parse user input into structured data
  ParsedInput parseUserInput(String input) {
    if (input.trim().isEmpty) {
      return ParsedInput.empty();
    }

    final cleanInput = input.trim();
    
    // Extract components
    final dtcCodes = extractDTCCodes(cleanInput);
    final vin = extractVIN(cleanInput);
    final vehicleInfo = extractVehicleInfo(cleanInput);
    final symptoms = extractSymptoms(cleanInput, dtcCodes, vin, vehicleInfo);

    return ParsedInput(
      dtcCodes: dtcCodes,
      vin: vin,
      vehicleInfo: vehicleInfo,
      symptoms: symptoms,
      originalInput: cleanInput,
    );
  }

  /// Extract DTC codes (P####, C####, B####, U####)
  List<String> extractDTCCodes(String input) {
    // Pattern: P, C, B, or U followed by 4 digits
    final dtcPattern = RegExp(r'\b([PCBU]\d{4})\b', caseSensitive: false);
    final matches = dtcPattern.allMatches(input.toUpperCase());
    return matches.map((m) => m.group(1)!).toList();
  }

  /// Extract VIN (17 alphanumeric characters, no I, O, Q)
  String? extractVIN(String input) {
    // VIN pattern: exactly 17 characters, A-Z (excluding I, O, Q) and 0-9
    final vinPattern = RegExp(r'\b([A-HJ-NPR-Z0-9]{17})\b', caseSensitive: false);
    final match = vinPattern.firstMatch(input.toUpperCase());
    return match?.group(1);
  }

  /// Extract vehicle information (year, make, model)
  VehicleInfo? extractVehicleInfo(String input) {
    // Extract year (1990-2025)
    final yearPattern = RegExp(r'\b(199\d|20[0-2]\d)\b');
    final yearMatch = yearPattern.firstMatch(input);
    final year = yearMatch != null ? int.parse(yearMatch.group(1)!) : null;

    // Common makes (case-insensitive)
    final makePattern = RegExp(
      r'\b(Honda|Toyota|Ford|Chevrolet|Chevy|GM|GMC|Dodge|Ram|Jeep|Chrysler|'
      r'Nissan|Mazda|Subaru|Hyundai|Kia|Volkswagen|VW|BMW|Mercedes|Benz|'
      r'Audi|Lexus|Acura|Infiniti|Volvo|Tesla|Porsche|Jaguar|Land Rover|'
      r'Mini|Fiat|Alfa Romeo|Mitsubishi|Suzuki|Buick|Cadillac|Lincoln|'
      r'Genesis|Polestar)\b',
      caseSensitive: false,
    );
    final makeMatch = makePattern.firstMatch(input);
    String? make = makeMatch?.group(1);
    
    // Normalize make names
    if (make != null) {
      make = _normalizeMake(make);
    }

    // Extract model (text after make, before next major keyword or DTC)
    String? model;
    if (make != null && makeMatch != null) {
      final afterMake = input.substring(makeMatch.end).trim();
      // Look for model: alphanumeric + hyphens, up to 20 chars, stops at DTC or year
      final modelPattern = RegExp(r'^([A-Za-z0-9\-\s]{1,20})(?:\s+[PCBU]\d{4}|\s+\d{4}|$)');
      final modelMatch = modelPattern.firstMatch(afterMake);
      if (modelMatch != null) {
        model = modelMatch.group(1)?.trim();
        // Remove trailing numbers that might be codes or years
        model = model?.replaceAll(RegExp(r'\s+\d{4}$'), '').trim();
      }
    }

    if (year != null || make != null || model != null) {
      return VehicleInfo(
        year: year,
        make: make,
        model: model,
      );
    }

    return null;
  }

  /// Extract symptoms (text remaining after removing codes and vehicle info)
  String? extractSymptoms(
    String input,
    List<String> dtcCodes,
    String? vin,
    VehicleInfo? vehicleInfo,
  ) {
    String remaining = input;

    // Remove DTC codes
    for (final code in dtcCodes) {
      remaining = remaining.replaceAll(RegExp(code, caseSensitive: false), '');
    }

    // Remove VIN
    if (vin != null) {
      remaining = remaining.replaceAll(RegExp(vin, caseSensitive: false), '');
    }

    // Remove vehicle info
    if (vehicleInfo != null) {
      if (vehicleInfo.year != null) {
        remaining = remaining.replaceAll(RegExp(r'\b${vehicleInfo.year}\b'), '');
      }
      if (vehicleInfo.make != null) {
        remaining = remaining.replaceAll(RegExp(vehicleInfo.make!, caseSensitive: false), '');
      }
      if (vehicleInfo.model != null) {
        remaining = remaining.replaceAll(RegExp(vehicleInfo.model!, caseSensitive: false), '');
      }
    }

    // Clean up: remove extra spaces, commas, "and", "on", "code", etc.
    remaining = remaining
        .replaceAll(RegExp(r'\b(code|codes|on|and|the|my|is|has|with)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'[,\s]+'), ' ')
        .trim();

    return remaining.isNotEmpty ? remaining : null;
  }

  /// Normalize make names (handle common variations)
  String _normalizeMake(String make) {
    final normalized = make.toLowerCase();
    switch (normalized) {
      case 'chevy':
        return 'Chevrolet';
      case 'vw':
        return 'Volkswagen';
      case 'benz':
        return 'Mercedes-Benz';
      default:
        return make[0].toUpperCase() + make.substring(1).toLowerCase();
    }
  }
}

/// Parsed input data
class ParsedInput {
  final List<String> dtcCodes;
  final String? vin;
  final VehicleInfo? vehicleInfo;
  final String? symptoms;
  final String originalInput;

  ParsedInput({
    required this.dtcCodes,
    required this.vin,
    required this.vehicleInfo,
    required this.symptoms,
    required this.originalInput,
  });

  factory ParsedInput.empty() {
    return ParsedInput(
      dtcCodes: [],
      vin: null,
      vehicleInfo: null,
      symptoms: null,
      originalInput: '',
    );
  }

  bool get hasCompleteInfo =>
      dtcCodes.isNotEmpty && (vehicleInfo != null || vin != null);

  bool get hasDTCButNoVehicle => dtcCodes.isNotEmpty && vehicleInfo == null && vin == null;

  bool get hasVehicleButNoDTC =>
      (vehicleInfo != null || vin != null) && dtcCodes.isEmpty;

  bool get hasAnyInfo =>
      dtcCodes.isNotEmpty || vehicleInfo != null || vin != null || (symptoms != null && symptoms!.isNotEmpty);

  @override
  String toString() {
    return 'ParsedInput(dtcCodes: $dtcCodes, vin: $vin, vehicle: $vehicleInfo, symptoms: $symptoms)';
  }
}

/// Vehicle information extracted from text
class VehicleInfo {
  final int? year;
  final String? make;
  final String? model;

  VehicleInfo({
    this.year,
    this.make,
    this.model,
  });

  bool get hasYear => year != null;
  bool get hasMake => make != null;
  bool get hasModel => model != null;
  bool get isComplete => hasYear && hasMake && hasModel;

  @override
  String toString() {
    final parts = <String>[];
    if (year != null) parts.add(year.toString());
    if (make != null) parts.add(make!);
    if (model != null) parts.add(model!);
    return parts.join(' ');
  }
}

