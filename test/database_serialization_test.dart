import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/diagnostic_session.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/models/enums.dart';

void main() {
  group('Database Serialization Tests', () {
    test('DiagnosticSession should serialize and deserialize correctly for SQLite', () {
      // Create test data
      final vehicle = Vehicle(
        vin: 'JM1BPBNY8M1309780',
        year: 2021,
        make: 'MAZDA',
        model: 'Mazda3',
        engine: '2.5L 4-Cylinder',
      );

      final steps = [
        DiagnosticStep(
          id: 'step1',
          index: 0,
          title: 'Check Airbag System Wiring',
          description: 'Inspect the wiring and connectors related to the airbag',
          tools: ['Flashlight', 'Multimeter'],
          status: StepStatus.passed,
          createdAt: DateTime.now(),
        ),
        DiagnosticStep(
          id: 'step2',
          index: 1,
          title: 'Inspect Clock Spring',
          description: 'Examine the clock spring for continuity',
          tools: ['Multimeter', 'Screwdriver set'],
          status: StepStatus.pending,
          createdAt: DateTime.now(),
        ),
      ];

      final originalSession = DiagnosticSession(
        id: 'test-session-123',
        vehicle: vehicle,
        dtcCodes: ['B0001', 'B0002'],
        symptoms: 'Airbag light is on',
        steps: steps,
        finalNotes: 'Found loose connection',
        status: SessionStatus.completed,
        syncStatus: SyncStatus.localOnly,
        createdAt: DateTime.now(),
        completedAt: DateTime.now(),
      );

      // Test serialization to map (for SQLite)
      final map = originalSession.toMap();
      
      // Verify that complex objects are JSON encoded as strings
      expect(map['vehicle_data'], isA<String>());
      expect(map['dtc_codes'], isA<String>());
      expect(map['steps_data'], isA<String>());
      
      // Test deserialization from map
      final deserializedSession = DiagnosticSession.fromMap(map);
      
      // Verify all data is preserved
      expect(deserializedSession.id, originalSession.id);
      expect(deserializedSession.vehicle.vin, originalSession.vehicle.vin);
      expect(deserializedSession.vehicle.make, originalSession.vehicle.make);
      expect(deserializedSession.dtcCodes, originalSession.dtcCodes);
      expect(deserializedSession.symptoms, originalSession.symptoms);
      expect(deserializedSession.steps.length, originalSession.steps.length);
      expect(deserializedSession.steps.first.title, originalSession.steps.first.title);
      expect(deserializedSession.finalNotes, originalSession.finalNotes);
      expect(deserializedSession.status, originalSession.status);
      expect(deserializedSession.syncStatus, originalSession.syncStatus);
    });

    test('DiagnosticSession should handle null and empty values correctly', () {
      final minimalSession = DiagnosticSession(
        id: 'minimal-session',
        vehicle: const Vehicle(),
        dtcCodes: [],
        symptoms: '',
        steps: [],
        status: SessionStatus.inProgress,
        syncStatus: SyncStatus.localOnly,
        createdAt: DateTime.now(),
      );

      // Test serialization and deserialization
      final map = minimalSession.toMap();
      final deserializedSession = DiagnosticSession.fromMap(map);

      expect(deserializedSession.id, minimalSession.id);
      expect(deserializedSession.dtcCodes, isEmpty);
      expect(deserializedSession.steps, isEmpty);
      expect(deserializedSession.symptoms, isEmpty);
      expect(deserializedSession.finalNotes, isNull);
    });

    test('DiagnosticSession should handle mixed format data (backwards compatibility)', () {
      // Simulate data that might come from an older version or different source
      final mixedFormatMap = {
        'id': 'mixed-format-session',
        'supabase_id': null,
        'vehicle_data': '{"vin":"TEST123","year":2020,"make":"Toyota","model":"Camry"}', // JSON string
        'dtc_codes': ['P0171', 'P0174'], // Direct list (legacy format)
        'symptoms': 'Engine runs rough',
        'steps_data': '[]', // JSON string
        'final_notes': null,
        'status': 'inProgress',
        'sync_status': 'localOnly',
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': null,
        'completed_at': null,
      };

      // Should handle mixed formats gracefully
      final session = DiagnosticSession.fromMap(mixedFormatMap);

      expect(session.id, 'mixed-format-session');
      expect(session.vehicle.vin, 'TEST123');
      expect(session.vehicle.make, 'Toyota');
      expect(session.dtcCodes, ['P0171', 'P0174']);
      expect(session.symptoms, 'Engine runs rough');
      expect(session.steps, isEmpty);
    });

    test('DiagnosticStep should serialize tools correctly', () {
      final step = DiagnosticStep(
        id: 'test-step',
        index: 0,
        title: 'Test Step',
        description: 'Test description',
        tools: ['Tool 1', 'Tool 2', 'Tool 3'],
        status: StepStatus.pending,
        createdAt: DateTime.now(),
      );

      final map = step.toMap();
      final deserializedStep = DiagnosticStep.fromMap(map);

      expect(deserializedStep.tools, step.tools);
      expect(deserializedStep.tools.length, 3);
      expect(deserializedStep.tools, contains('Tool 1'));
    });

    test('Vehicle should handle null values correctly', () {
      const vehicle = Vehicle(); // All nulls
      final map = vehicle.toMap();
      final deserializedVehicle = Vehicle.fromMap(map);

      expect(deserializedVehicle.vin, isNull);
      expect(deserializedVehicle.make, isNull);
      expect(deserializedVehicle.model, isNull);
      expect(deserializedVehicle.year, isNull);
    });
  });
}
