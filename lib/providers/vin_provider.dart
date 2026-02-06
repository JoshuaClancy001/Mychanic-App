import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/vehicle.dart';
import '../services/vin_decoder_service.dart';
import '../utils/vin_validator.dart';

/// Current VIN input provider
final vinInputProvider = StateProvider<String>((ref) => '');

/// VIN validation result provider
final vinValidationProvider = Provider<VinValidationResult>((ref) {
  final vin = ref.watch(vinInputProvider);
  
  if (vin.isEmpty) {
    return VinValidationResult.valid();
  }
  
  // Clean VIN input
  final cleanVin = VinValidator.cleanVin(vin);
  
  // Validate format first
  final formatResult = VinValidator.validateFormat(cleanVin);
  if (!formatResult.isValid) {
    return formatResult;
  }
  
  // If format is valid and VIN is complete, validate check digit
  if (cleanVin.length == 17) {
    return VinValidator.validateCheckDigit(cleanVin);
  }
  
  return formatResult;
});

/// Basic VIN info provider (extracted locally)
final vinBasicInfoProvider = Provider<VinBasicInfo>((ref) {
  final vin = ref.watch(vinInputProvider);
  final cleanVin = VinValidator.cleanVin(vin);
  
  if (cleanVin.length == 17) {
    return VinValidator.extractBasicInfo(cleanVin);
  }
  
  return VinBasicInfo.empty();
});

/// VIN decode provider (API call)
final vinDecodeProvider = FutureProvider<VinDecodeResult?>((ref) async {
  final vin = ref.watch(vinInputProvider);
  final validation = ref.watch(vinValidationProvider);
  
  // Only decode if VIN is valid and complete
  if (!validation.isValid || vin.length != 17) {
    return null;
  }
  
  final cleanVin = VinValidator.cleanVin(vin);
  
  // Add small delay to avoid excessive API calls while typing
  await Future.delayed(const Duration(milliseconds: 500));
  
  // Check if VIN hasn't changed during delay
  final currentVin = ref.read(vinInputProvider);
  if (VinValidator.cleanVin(currentVin) != cleanVin) {
    return null;
  }
  
  return await VinDecoderService.decodeVin(cleanVin);
});

/// Vehicle info provider (combines basic info and API result)
final vehicleInfoProvider = Provider<Vehicle?>((ref) {
  final decodeResult = ref.watch(vinDecodeProvider);
  final basicInfo = ref.watch(vinBasicInfoProvider);
  final vin = ref.watch(vinInputProvider);
  
  // If API decode is successful, use that
  if (decodeResult.hasValue && decodeResult.value?.isSuccess == true) {
    return decodeResult.value!.vehicle;
  }
  
  // Fallback to basic info if available
  if (basicInfo.hasData && vin.length == 17) {
    return Vehicle(
      vin: VinValidator.cleanVin(vin),
      year: basicInfo.modelYear,
      make: basicInfo.manufacturerHint,
      model: null, // Can't determine model without API
    );
  }
  
  return null;
});

/// Manual vehicle entry provider
final manualVehicleProvider = StateProvider<Vehicle?>((ref) => null);

/// Final vehicle provider (API result or manual entry)
final finalVehicleProvider = Provider<Vehicle?>((ref) {
  final manual = ref.watch(manualVehicleProvider);
  final apiVehicle = ref.watch(vehicleInfoProvider);
  
  // Manual entry takes precedence
  return manual ?? apiVehicle;
});

/// Vehicle makes provider
final vehicleMakesProvider = FutureProvider<List<String>>((ref) async {
  return await VinDecoderService.getVehicleMakes();
});

/// Vehicle models provider
final vehicleModelsProvider = FutureProvider.family<List<String>, VehicleModelsParams>((ref, params) async {
  return await VinDecoderService.getModelsForMake(params.make, params.year);
});

/// VIN decoder service availability provider
final vinServiceAvailableProvider = FutureProvider<bool>((ref) async {
  return await VinDecoderService.isServiceAvailable();
});

/// VIN state notifier for more complex state management
class VinStateNotifier extends StateNotifier<VinState> {
  VinStateNotifier() : super(VinState.initial());

  void updateVin(String vin) {
    final cleanVin = VinValidator.cleanVin(vin);
    final validation = VinValidator.validateFormat(cleanVin);
    
    state = state.copyWith(
      vin: vin,
      cleanVin: cleanVin,
      validation: validation,
    );

    // If VIN is complete and valid, trigger API lookup
    if (cleanVin.length == 17 && validation.isValid) {
      final checkDigitValidation = VinValidator.validateCheckDigit(cleanVin);
      state = state.copyWith(validation: checkDigitValidation);
      
      if (checkDigitValidation.isValid) {
        _decodeVin(cleanVin);
      }
    }
  }

  void setManualVehicle(Vehicle vehicle) {
    state = state.copyWith(
      manualVehicle: vehicle,
      isManualEntry: true,
    );
  }

  void clearManualEntry() {
    state = state.copyWith(
      manualVehicle: null,
      isManualEntry: false,
    );
  }

  Future<void> _decodeVin(String vin) async {
    state = state.copyWith(isDecoding: true, decodeError: null);
    
    try {
      final result = await VinDecoderService.decodeVin(vin);
      
      if (result.isSuccess && result.vehicle != null) {
        state = state.copyWith(
          decodedVehicle: result.vehicle,
          isDecoding: false,
        );
      } else {
        state = state.copyWith(
          isDecoding: false,
          decodeError: result.error ?? 'Failed to decode VIN',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isDecoding: false,
        decodeError: e.toString(),
      );
    }
  }

  void reset() {
    state = VinState.initial();
  }
}

/// VIN state provider using StateNotifier
final vinStateProvider = StateNotifierProvider<VinStateNotifier, VinState>((ref) {
  return VinStateNotifier();
});

/// VIN state class
class VinState {
  final String vin;
  final String cleanVin;
  final VinValidationResult validation;
  final Vehicle? decodedVehicle;
  final Vehicle? manualVehicle;
  final bool isDecoding;
  final String? decodeError;
  final bool isManualEntry;

  const VinState({
    required this.vin,
    required this.cleanVin,
    required this.validation,
    this.decodedVehicle,
    this.manualVehicle,
    this.isDecoding = false,
    this.decodeError,
    this.isManualEntry = false,
  });

  factory VinState.initial() {
    return VinState(
      vin: '',
      cleanVin: '',
      validation: VinValidationResult.valid(),
    );
  }

  VinState copyWith({
    String? vin,
    String? cleanVin,
    VinValidationResult? validation,
    Vehicle? decodedVehicle,
    Vehicle? manualVehicle,
    bool? isDecoding,
    String? decodeError,
    bool? isManualEntry,
  }) {
    return VinState(
      vin: vin ?? this.vin,
      cleanVin: cleanVin ?? this.cleanVin,
      validation: validation ?? this.validation,
      decodedVehicle: decodedVehicle ?? this.decodedVehicle,
      manualVehicle: manualVehicle ?? this.manualVehicle,
      isDecoding: isDecoding ?? this.isDecoding,
      decodeError: decodeError ?? this.decodeError,
      isManualEntry: isManualEntry ?? this.isManualEntry,
    );
  }

  Vehicle? get currentVehicle => manualVehicle ?? decodedVehicle;
  bool get hasValidVehicle => currentVehicle?.isComplete ?? false;
  bool get canProceed => hasValidVehicle && validation.isValid;
}

/// Parameters for vehicle models provider
class VehicleModelsParams {
  final String make;
  final int? year;

  const VehicleModelsParams({
    required this.make,
    this.year,
  });
  
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VehicleModelsParams &&
          runtimeType == other.runtimeType &&
          make == other.make &&
          year == other.year;

  @override
  int get hashCode => make.hashCode ^ year.hashCode;
}
