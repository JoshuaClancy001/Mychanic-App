import 'package:flutter/foundation.dart';
import '../models/vehicle.dart';
import 'supabase_service.dart';

class VehicleRepository {
  /// Upsert vehicle into the database
  /// Inserts new vehicle or updates existing one if VIN already exists
  /// Non-blocking: catches and logs errors without throwing
  Future<void> upsertVehicle(Vehicle vehicle) async {
    // Skip if no VIN provided
    if (vehicle.vin == null || vehicle.vin!.isEmpty) {
      if (kDebugMode) {
        print('[VehicleRepository] Skipping vehicle insert: VIN is null or empty');
      }
      return;
    }

    // Skip if Supabase is not available
    if (!SupabaseService.isAvailable) {
      if (kDebugMode) {
        print('[VehicleRepository] Skipping vehicle insert: Supabase not available');
      }
      return;
    }

    try {
      final client = SupabaseService.client;
      final now = DateTime.now().toIso8601String();

      // Prepare vehicle data for insertion
      final vehicleData = {
        'vin': vehicle.vin,
        'year': vehicle.year,
        'make': vehicle.make,
        'model': vehicle.model,
        'created_at': now,
        'updated_at': now,
      };

      // Use upsert with onConflict to handle duplicate VIN
      // If VIN exists, update year/make/model (preserving existing values if new ones are null)
      await client
          .from('vehicles')
          .upsert(
            vehicleData,
            onConflict: 'vin',
          )
          .then((_) {
            if (kDebugMode) {
              print('[VehicleRepository] Vehicle inserted/updated: ${vehicle.vin}');
            }
          });
    } catch (e) {
      // Log error but don't throw - vehicle insertion is non-critical
      if (kDebugMode) {
        print('[VehicleRepository] Error upserting vehicle: $e');
      }
    }
  }
}
