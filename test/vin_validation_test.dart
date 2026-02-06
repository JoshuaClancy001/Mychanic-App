import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/utils/vin_validator.dart';
import 'package:mychanic/services/vin_decoder_service.dart';

void main() {
  group('VIN Validation Tests', () {
    
    group('Format Validation', () {
      test('should validate correct VIN format', () {
        const validVin = 'JM1BPBNY8M1309780'; // User's 2021 Mazda 3
        final result = VinValidator.validateFormat(validVin);
        
        expect(result.isValid, true);
        expect(result.error, null);
        expect(result.level, VinValidationLevel.format);
      });

      test('should reject VIN with wrong length', () {
        const shortVin = 'JM1BPBNY8M130978'; // 16 characters (missing 1)
        final result = VinValidator.validateFormat(shortVin);
        
        expect(result.isValid, false);
        expect(result.error, contains('must be 17 characters'));
      });

      test('should reject VIN with invalid characters (I, O, Q)', () {
        const invalidVin = 'JM1BPBNY8M130978I'; // Contains 'I'
        final result = VinValidator.validateFormat(invalidVin);
        
        expect(result.isValid, false);
        expect(result.error, contains('cannot contain letters I, O, or Q'));
      });

      test('should reject empty VIN', () {
        const emptyVin = '';
        final result = VinValidator.validateFormat(emptyVin);
        
        expect(result.isValid, false);
        expect(result.error, contains('VIN is required'));
      });

      test('should reject VIN with special characters', () {
        const invalidVin = 'JM1BPBNY8M1309-80'; // Contains dash
        final result = VinValidator.validateFormat(invalidVin);
        
        expect(result.isValid, false);
        expect(result.error, contains('invalid characters'));
      });
    });

    group('Check Digit Validation', () {
      test('should validate correct check digit for user\'s Mazda VIN', () {
        const validVin = 'JM1BPBNY8M1309780'; // User's actual VIN
        final result = VinValidator.validateCheckDigit(validVin);
        
        expect(result.isValid, true);
        expect(result.error, null);
        expect(result.level, VinValidationLevel.checkDigit);
      });

      test('should reject VIN with incorrect check digit', () {
        const invalidVin = 'JM1BPBNY8M1309785'; // Wrong check digit (5 instead of 0)
        final result = VinValidator.validateCheckDigit(invalidVin);
        
        expect(result.isValid, false);
        expect(result.error, contains('Invalid check digit'));
      });

      test('should validate known Honda VIN with check digit', () {
        const hondaVin = '1HGBH41JXMN109186'; // Known valid Honda VIN
        final result = VinValidator.validateCheckDigit(hondaVin);
        
        expect(result.isValid, true);
        expect(result.error, null);
      });
    });

    group('Basic Info Extraction', () {
      test('should extract basic info from user\'s Mazda VIN', () {
        const mazda3Vin = 'JM1BPBNY8M1309780';
        final basicInfo = VinValidator.extractBasicInfo(mazda3Vin);
        
        expect(basicInfo.hasData, true);
        expect(basicInfo.wmi, 'JM1'); // Mazda WMI
        expect(basicInfo.modelYear, 2021); // M = 2021 in second cycle
        expect(basicInfo.countryCode, 'Asia'); // J prefix = Asia
        expect(basicInfo.manufacturerHint, null); // JM1 not in our basic list
      });

      test('should extract info from Honda VIN', () {
        const hondaVin = '1HGBH41JXMN109186';
        final basicInfo = VinValidator.extractBasicInfo(hondaVin);
        
        expect(basicInfo.hasData, true);
        expect(basicInfo.wmi, '1HG');
        expect(basicInfo.countryCode, 'United States');
        expect(basicInfo.manufacturerHint, 'Honda');
      });

      test('should handle incomplete VIN gracefully', () {
        const incompleteVin = 'JM1BPBNY8M';
        final basicInfo = VinValidator.extractBasicInfo(incompleteVin);
        
        expect(basicInfo.hasData, false);
        expect(basicInfo.wmi, '');
      });
    });

    group('VIN Utilities', () {
      test('should clean VIN input correctly', () {
        const messyVin = ' jm1 bpb ny8m 1309780 ';
        final cleanVin = VinValidator.cleanVin(messyVin);
        
        expect(cleanVin, 'JM1BPBNY8M1309780');
      });

      test('should format VIN for display', () {
        const vin = 'JM1BPBNY8M1309780';
        final formatted = VinValidator.formatVin(vin);
        
        expect(formatted, 'JM1 BPB NY8 M1309780');
      });
    });
  });

  group('VIN Decoder Service Tests', () {
    
    group('Successful Decode Tests', () {
      test('should decode user\'s 2021 Mazda 3 VIN correctly', () async {
        const mazda3Vin = 'JM1BPBNY8M1309780';
        final result = await VinDecoderService.decodeVin(mazda3Vin);
        
        expect(result.isSuccess, true);
        expect(result.error, null);
        expect(result.vehicle, isNotNull);
        
        if (result.vehicle != null) {
          final vehicle = result.vehicle!;
          print('Decoded Vehicle: $vehicle');
          
          // Verify basic VIN info
          expect(vehicle.vin, mazda3Vin);
          
          // Check if we got the expected data (API might vary)
          if (vehicle.make != null) {
            expect(vehicle.make!.toUpperCase(), contains('MAZDA'));
          }
          
          if (vehicle.year != null) {
            expect(vehicle.year, 2021);
          }
          
          if (vehicle.model != null) {
            // API might return "3" or "Mazda3" or similar variations
            expect(vehicle.model!.toLowerCase(), anyOf(
              contains('3'),
              contains('mazda3'),
              contains('hatchback'),
            ));
          }
        }
      }, timeout: const Timeout(Duration(seconds: 15)));

      test('should decode Honda Civic VIN correctly', () async {
        const hondaVin = '1HGBH41JXMN109186';
        final result = await VinDecoderService.decodeVin(hondaVin);
        
        expect(result.isSuccess, true);
        expect(result.vehicle, isNotNull);
        
        if (result.vehicle != null) {
          final vehicle = result.vehicle!;
          print('Decoded Honda: $vehicle');
          
          expect(vehicle.vin, hondaVin);
          
          if (vehicle.make != null) {
            expect(vehicle.make!.toUpperCase(), contains('HONDA'));
          }
        }
      }, timeout: const Timeout(Duration(seconds: 15)));
    });

    group('Error Handling Tests', () {
      test('should handle invalid VIN format gracefully', () async {
        const invalidVin = '12345'; // Too short
        final result = await VinDecoderService.decodeVin(invalidVin);
        
        expect(result.isSuccess, false);
        expect(result.error, isNotNull);
        expect(result.error, contains('must be exactly 17 characters'));
        expect(result.vehicle, null);
      });

      test('should handle VIN with invalid characters', () async {
        const invalidVin = 'JM1BPBNY8M130978I'; // Contains 'I'
        final result = await VinDecoderService.decodeVin(invalidVin);
        
        // NHTSA API might accept invalid characters, so we test our local validation
        // The service should either reject it or return minimal data
        if (result.isSuccess) {
          print('API accepted invalid VIN (lenient): ${result.vehicle}');
          // If API accepts it, our local validation should still catch it
          final localValidation = VinValidator.validateFormat(invalidVin);
          expect(localValidation.isValid, false);
        } else {
          expect(result.error, isNotNull);
          expect(result.vehicle, null);
        }
      });

      test('should handle potentially non-existent VIN', () async {
        const fakeVin = 'AAAAAAAAAAAAAAAAA'; // Likely non-existent
        final result = await VinDecoderService.decodeVin(fakeVin);
        
        // Could succeed with empty data or fail - both are acceptable
        if (!result.isSuccess) {
          expect(result.error, isNotNull);
        } else {
          // If it succeeds, vehicle might have minimal data
          expect(result.vehicle, isNotNull);
        }
      }, timeout: const Timeout(Duration(seconds: 15)));
    });

    group('Service Availability Tests', () {
      test('should check if NHTSA service is available', () async {
        final isAvailable = await VinDecoderService.isServiceAvailable();
        
        // Service availability can vary, so we just test that the method works
        expect(isAvailable, isA<bool>());
        print('NHTSA Service Available: $isAvailable');
      }, timeout: const Timeout(Duration(seconds: 10)));

      test('should get vehicle makes list', () async {
        final makes = await VinDecoderService.getVehicleMakes();
        
        // Should return a list (might be empty if service is down)
        expect(makes, isA<List<String>>());
        print('Number of makes available: ${makes.length}');
        
        if (makes.isNotEmpty) {
          expect(makes, contains(anyOf('MAZDA', 'HONDA', 'TOYOTA', 'FORD')));
        }
      }, timeout: const Timeout(Duration(seconds: 15)));
    });
  });

  group('Integration Tests', () {
    test('complete VIN validation and decode flow for user\'s Mazda', () async {
      const userVin = 'JM1BPBNY8M1309780';
      
      // Step 1: Format validation
      final formatResult = VinValidator.validateFormat(userVin);
      expect(formatResult.isValid, true);
      print('✓ Format validation passed');
      
      // Step 2: Check digit validation
      final checkDigitResult = VinValidator.validateCheckDigit(userVin);
      expect(checkDigitResult.isValid, true);
      print('✓ Check digit validation passed');
      
      // Step 3: Basic info extraction
      final basicInfo = VinValidator.extractBasicInfo(userVin);
      expect(basicInfo.hasData, true);
      expect(basicInfo.modelYear, 2021);
      print('✓ Basic info extraction: ${basicInfo.formattedInfo}');
      
      // Step 4: API decode
      final decodeResult = await VinDecoderService.decodeVin(userVin);
      if (decodeResult.isSuccess) {
        print('✓ API decode successful: ${decodeResult.vehicle}');
        expect(decodeResult.vehicle?.year, 2021);
      } else {
        print('⚠ API decode failed (service might be down): ${decodeResult.error}');
      }
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('negative test flow with invalid VIN', () async {
      const invalidVin = 'INVALID_VIN_123';
      
      // Step 1: Should fail format validation
      final formatResult = VinValidator.validateFormat(invalidVin);
      expect(formatResult.isValid, false);
      print('✓ Invalid VIN correctly rejected at format validation');
      
      // Step 2: API should also reject it
      final decodeResult = await VinDecoderService.decodeVin(invalidVin);
      expect(decodeResult.isSuccess, false);
      print('✓ Invalid VIN correctly rejected by API: ${decodeResult.error}');
    });

    test('incomplete VIN handling', () {
      const incompleteVin = 'JM1BPBNY8M'; // Only 10 characters
      
      // Should fail format validation
      final formatResult = VinValidator.validateFormat(incompleteVin);
      expect(formatResult.isValid, false);
      expect(formatResult.error, contains('17 characters'));
      print('✓ Incomplete VIN correctly rejected');
      
      // Basic info should return empty
      final basicInfo = VinValidator.extractBasicInfo(incompleteVin);
      expect(basicInfo.hasData, false);
      print('✓ Incomplete VIN returns empty basic info');
    });
  });
}
