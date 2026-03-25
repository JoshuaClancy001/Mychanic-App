import 'package:flutter/foundation.dart';
import '../models/vehicle.dart';
import 'supabase_service.dart';

class VehicleRepository {
  /// Note: Vehicle data is now stored directly in interactive_diagnostic_sessions
  /// This repository is deprecated and kept only for backwards compatibility.
  /// Vehicle upserts are no longer needed as vehicle data is embedded in sessions.

  /// Upsert vehicle into the database
  /// This is now deprecated - vehicle data is embedded in interactive_diagnostic_sessions
  /// Non-blocking: catches and logs errors without throwing
  @deprecated
  Future<void> upsertVehicle(Vehicle vehicle) async {
    // Skip - vehicles table no longer exists
    // Vehicle data is now embedded directly in interactive_diagnostic_sessions
    if (kDebugMode) {
      print(
        '[VehicleRepository] Vehicle upsert skipped (vehicles table deprecated)',
      );
      print(
        '[VehicleRepository] Vehicle data is now embedded in interactive_diagnostic_sessions',
      );
    }
  }
}
