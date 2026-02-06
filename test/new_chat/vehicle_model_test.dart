import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/models/vehicle.dart';

/// Tests for Vehicle model and edge cases
void main() {
  group('Vehicle Creation', () {
    test('should create vehicle with all fields', () {
      final vehicle = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
        engine: '2.0L',
        mileage: 45000,
      );

      expect(vehicle.vin, equals('JH4KA7561MC123456'));
      expect(vehicle.year, equals(2021));
      expect(vehicle.make, equals('Honda'));
      expect(vehicle.model, equals('Accord'));
      expect(vehicle.engine, equals('2.0L'));
      expect(vehicle.mileage, equals(45000));
    });

    test('should create empty vehicle with all null fields', () {
      final vehicle = Vehicle(
        vin: null,
        year: null,
        make: null,
        model: null,
      );

      expect(vehicle.vin, isNull);
      expect(vehicle.year, isNull);
      expect(vehicle.make, isNull);
      expect(vehicle.model, isNull);
    });

    test('should create vehicle with partial information', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      expect(vehicle.vin, isNull);
      expect(vehicle.year, equals(2021));
      expect(vehicle.make, equals('Honda'));
      expect(vehicle.model, equals('Accord'));
    });
  });

  group('Vehicle VIN Edge Cases', () {
    test('should handle valid 17-character VIN', () {
      final vehicle = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      expect(vehicle.vin, isNotNull);
      expect(vehicle.vin!.length, equals(17));
    });

    test('should handle lowercase VIN', () {
      final vehicle = Vehicle(
        vin: 'jh4ka7561mc123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      expect(vehicle.vin, equals('jh4ka7561mc123456'));
    });

    test('should handle VIN shorter than 17 characters', () {
      final vehicle = Vehicle(
        vin: 'SHORT',
        year: 2020,
        make: 'Ford',
        model: 'F-150',
      );

      expect(vehicle.vin, equals('SHORT'));
      expect(vehicle.vin!.length, lessThan(17));
    });

    test('should handle VIN longer than 17 characters', () {
      final vehicle = Vehicle(
        vin: 'VERYLONGVIN1234567890',
        year: 2020,
        make: 'Tesla',
        model: 'Model 3',
      );

      expect(vehicle.vin!.length, greaterThan(17));
    });

    test('should handle VIN with invalid characters', () {
      final vehicle = Vehicle(
        vin: 'INVALID123VIN456O', // Contains 'O'
        year: 2020,
        make: 'Toyota',
        model: 'Camry',
      );

      expect(vehicle.vin, equals('INVALID123VIN456O'));
    });
  });

  group('Vehicle Year Edge Cases', () {
    test('should handle valid current year', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2024,
        make: 'Tesla',
        model: 'Model 3',
      );

      expect(vehicle.year, equals(2024));
    });

    test('should handle very old year', () {
      final vehicle = Vehicle(
        vin: null,
        year: 1900,
        make: 'Ford',
        model: 'Model T',
      );

      expect(vehicle.year, equals(1900));
    });

    test('should handle future year', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2050,
        make: 'Tesla',
        model: 'Cybertruck',
      );

      expect(vehicle.year, equals(2050));
    });

    test('should handle boundary years', () {
      final vehicle1990 = Vehicle(vin: null, year: 1990, make: 'Honda', model: 'Civic');
      final vehicle2026 = Vehicle(vin: null, year: 2026, make: 'Tesla', model: 'Model S');

      expect(vehicle1990.year, equals(1990));
      expect(vehicle2026.year, equals(2026));
    });
  });

  group('Vehicle Make/Model Edge Cases', () {
    test('should handle single-word make', () {
      final makes = ['Honda', 'Toyota', 'Ford', 'BMW', 'Tesla'];

      for (final make in makes) {
        final vehicle = Vehicle(vin: null, year: 2021, make: make, model: 'Model');
        expect(vehicle.make, equals(make));
      }
    });

    test('should handle multi-word make', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'Land Rover',
        model: 'Range Rover',
      );

      expect(vehicle.make, equals('Land Rover'));
    });

    test('should handle make with special characters', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: "O'Brien Motors",
        model: 'Special Edition',
      );

      expect(vehicle.make, contains("'"));
    });

    test('should handle very long make name', () {
      final longMake = 'A' * 100;
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: longMake,
        model: 'Model',
      );

      expect(vehicle.make!.length, equals(100));
    });

    test('should handle model with hyphens', () {
      final models = ['F-150', 'CR-V', 'X5', 'E-Class'];

      for (final model in models) {
        final vehicle = Vehicle(vin: null, year: 2021, make: 'Brand', model: model);
        expect(vehicle.model, equals(model));
      }
    });

    test('should handle model with numbers', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'BMW',
        model: 'X5',
      );

      expect(vehicle.model, contains('5'));
    });

    test('should handle model with spaces', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'Jeep',
        model: 'Grand Cherokee',
      );

      expect(vehicle.model, equals('Grand Cherokee'));
    });
  });

  group('Vehicle Mileage Edge Cases', () {
    test('should handle zero mileage', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2024,
        make: 'Tesla',
        model: 'Model S',
        mileage: 0,
      );

      expect(vehicle.mileage, equals(0));
    });

    test('should handle normal mileage', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2020,
        make: 'Honda',
        model: 'Accord',
        mileage: 45000,
      );

      expect(vehicle.mileage, equals(45000));
    });

    test('should handle very high mileage', () {
      final vehicle = Vehicle(
        vin: null,
        year: 1990,
        make: 'Toyota',
        model: 'Camry',
        mileage: 999999,
      );

      expect(vehicle.mileage, equals(999999));
    });

    test('should handle null mileage', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'Ford',
        model: 'Mustang',
      );

      expect(vehicle.mileage, isNull);
    });
  });

  group('Vehicle Serialization', () {
    test('should serialize to map and deserialize back', () {
      final original = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
        engine: '2.0L',
        mileage: 45000,
      );

      final map = original.toMap();
      final deserialized = Vehicle.fromMap(map);

      expect(deserialized.vin, equals(original.vin));
      expect(deserialized.year, equals(original.year));
      expect(deserialized.make, equals(original.make));
      expect(deserialized.model, equals(original.model));
      expect(deserialized.engine, equals(original.engine));
      expect(deserialized.mileage, equals(original.mileage));
    });

    test('should serialize vehicle with null fields', () {
      final original = Vehicle(
        vin: null,
        year: null,
        make: null,
        model: null,
      );

      final map = original.toMap();
      final deserialized = Vehicle.fromMap(map);

      expect(deserialized.vin, isNull);
      expect(deserialized.year, isNull);
      expect(deserialized.make, isNull);
      expect(deserialized.model, isNull);
    });

    test('should serialize vehicle with special characters', () {
      final original = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: "O'Brien",
        model: "Model-X/2000",
      );

      final map = original.toMap();
      final deserialized = Vehicle.fromMap(map);

      expect(deserialized.make, contains("'"));
      expect(deserialized.model, contains('/'));
    });
  });

  group('Vehicle String Representation', () {
    test('should display full vehicle info when all fields present', () {
      final vehicle = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      final str = vehicle.toString();
      expect(str, contains('2021'));
      expect(str, contains('Honda'));
      expect(str, contains('Accord'));
    });

    test('should handle toString with null VIN', () {
      final vehicle = Vehicle(
        vin: null,
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      final str = vehicle.toString();
      expect(str, isNotNull);
      expect(str, isNotEmpty);
    });

    test('should handle toString with all null fields', () {
      final vehicle = Vehicle(
        vin: null,
        year: null,
        make: null,
        model: null,
      );

      final str = vehicle.toString();
      expect(str, equals('No vehicle info'));
    });
  });

  group('Vehicle Equality', () {
    test('should consider vehicles with same VIN as equal', () {
      final vehicle1 = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      final vehicle2 = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      expect(vehicle1 == vehicle2, isTrue);
    });

    test('should consider vehicles with different VINs as not equal', () {
      final vehicle1 = Vehicle(
        vin: 'JH4KA7561MC123456',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      final vehicle2 = Vehicle(
        vin: 'DIFFERENT12345678',
        year: 2021,
        make: 'Honda',
        model: 'Accord',
      );

      expect(vehicle1 == vehicle2, isFalse);
    });
  });
}

