import 'package:dio/dio.dart';
import '../models/vehicle.dart';

class VinDecoderService {
  static const String _nhtsaBaseUrl = 'https://vpic.nhtsa.dot.gov/api';
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  ));

  /// Decode VIN using NHTSA API
  static Future<VinDecodeResult> decodeVin(String vin) async {
    try {
      final cleanVin = vin.replaceAll(RegExp(r'\s+'), '').toUpperCase();
      
      if (cleanVin.length != 17) {
        return VinDecodeResult.error('VIN must be exactly 17 characters');
      }

      final response = await _dio.get(
        '$_nhtsaBaseUrl/vehicles/DecodeVin/$cleanVin',
        queryParameters: {'format': 'json'},
      );

      if (response.statusCode != 200) {
        return VinDecodeResult.error('Failed to decode VIN: ${response.statusCode}');
      }

      final data = response.data as Map<String, dynamic>;
      final results = data['Results'] as List<dynamic>?;

      if (results == null || results.isEmpty) {
        return VinDecodeResult.error('No vehicle data found for this VIN');
      }

      // Parse NHTSA response into Vehicle object
      final vehicle = _parseNhtsaResponse(results, cleanVin);
      
      if (vehicle.make == null && vehicle.model == null) {
        return VinDecodeResult.error('Unable to decode vehicle information from VIN');
      }

      return VinDecodeResult.success(vehicle);

    } on DioException catch (e) {
      return VinDecodeResult.error(_handleDioError(e));
    } catch (e) {
      return VinDecodeResult.error('Unexpected error: ${e.toString()}');
    }
  }

  /// Parse NHTSA API response into Vehicle object
  static Vehicle _parseNhtsaResponse(List<dynamic> results, String vin) {
    final Map<String, String> vehicleData = {};
    
    // Convert results array to map
    for (final result in results) {
      final variable = result['Variable'] as String?;
      final value = result['Value'] as String?;
      
      if (variable != null && value != null && value.isNotEmpty) {
        vehicleData[variable] = value;
      }
    }

    // Extract relevant fields
    final make = _extractValue(vehicleData, ['Make']);
    final model = _extractValue(vehicleData, ['Model']);
    final yearStr = _extractValue(vehicleData, ['Model Year']);
    final engine = _extractEngineInfo(vehicleData);

    // Parse year
    int? year;
    if (yearStr != null && yearStr.isNotEmpty) {
      year = int.tryParse(yearStr);
    }

    return Vehicle(
      vin: vin,
      year: year,
      make: make,
      model: model,
      engine: engine,
    );
  }

  /// Extract value from vehicle data map with multiple possible keys
  static String? _extractValue(Map<String, String> data, List<String> possibleKeys) {
    for (final key in possibleKeys) {
      final value = data[key];
      if (value != null && value.isNotEmpty && value != 'Not Applicable') {
        return value;
      }
    }
    return null;
  }

  /// Extract and format engine information
  static String? _extractEngineInfo(Map<String, String> data) {
    final displacement = _extractValue(data, [
      'Displacement (L)',
      'Displacement (CC)',
      'Engine Displacement (L)',
    ]);
    
    final cylinders = _extractValue(data, [
      'Engine Number of Cylinders',
      'Cylinders',
    ]);
    
    final fuelType = _extractValue(data, [
      'Fuel Type - Primary',
      'Primary Fuel Type',
    ]);

    final parts = <String>[];
    
    if (displacement != null) {
      parts.add('${displacement}L');
    }
    
    if (cylinders != null) {
      parts.add('$cylinders-Cylinder');
    }
    
    if (fuelType != null && fuelType.toLowerCase() != 'gasoline') {
      parts.add(fuelType);
    }

    return parts.isNotEmpty ? parts.join(' ') : null;
  }

  /// Handle Dio errors with user-friendly messages
  static String _handleDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return 'Connection timed out. Please check your internet connection.';
      case DioExceptionType.receiveTimeout:
        return 'Server response timed out. Please try again.';
      case DioExceptionType.badResponse:
        return 'Server error (${e.response?.statusCode}). Please try again later.';
      case DioExceptionType.connectionError:
        return 'Unable to connect to server. Please check your internet connection.';
      case DioExceptionType.unknown:
        return 'Network error. Please check your internet connection.';
      default:
        return 'Failed to decode VIN. Please try again.';
    }
  }

  /// Check if VIN decoder service is available
  static Future<bool> isServiceAvailable() async {
    try {
      final response = await _dio.get(
        '$_nhtsaBaseUrl/vehicles/GetMakesForVehicleType/car',
        queryParameters: {'format': 'json'},
        options: Options(
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Get all vehicle makes (for dropdown/suggestions)
  static Future<List<String>> getVehicleMakes() async {
    try {
      final response = await _dio.get(
        '$_nhtsaBaseUrl/vehicles/GetMakesForVehicleType/car',
        queryParameters: {'format': 'json'},
      );

      if (response.statusCode != 200) return [];

      final data = response.data as Map<String, dynamic>;
      final results = data['Results'] as List<dynamic>?;

      if (results == null) return [];

      return results
          .map((result) => result['MakeName'] as String?)
          .where((make) => make != null)
          .cast<String>()
          .toList()
        ..sort();

    } catch (e) {
      return [];
    }
  }

  /// Get models for a specific make and year
  static Future<List<String>> getModelsForMake(String make, int? year) async {
    try {
      String endpoint = '$_nhtsaBaseUrl/vehicles/GetModelsForMake/$make';
      if (year != null) {
        endpoint = '$_nhtsaBaseUrl/vehicles/GetModelsForMakeYear/make/$make/year/$year';
      }

      final response = await _dio.get(
        endpoint,
        queryParameters: {'format': 'json'},
      );

      if (response.statusCode != 200) return [];

      final data = response.data as Map<String, dynamic>;
      final results = data['Results'] as List<dynamic>?;

      if (results == null) return [];

      return results
          .map((result) => result['Model_Name'] as String?)
          .where((model) => model != null)
          .cast<String>()
          .toList()
        ..sort();

    } catch (e) {
      return [];
    }
  }
}

/// Result of VIN decoding operation
class VinDecodeResult {
  final bool isSuccess;
  final Vehicle? vehicle;
  final String? error;

  const VinDecodeResult._({
    required this.isSuccess,
    this.vehicle,
    this.error,
  });

  factory VinDecodeResult.success(Vehicle vehicle) {
    return VinDecodeResult._(
      isSuccess: true,
      vehicle: vehicle,
    );
  }

  factory VinDecodeResult.error(String error) {
    return VinDecodeResult._(
      isSuccess: false,
      error: error,
    );
  }
}
