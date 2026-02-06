import 'package:flutter_test/flutter_test.dart';
import 'package:mychanic/utils/dtc_validator.dart';

void main() {
  group('DtcValidator', () {
    group('isValidDtcFormat', () {
      test('should validate correctly formatted DTCs', () {
        // Valid Powertrain codes
        expect(DtcValidator.isValidDtcFormat('P0301'), isTrue);
        expect(DtcValidator.isValidDtcFormat('P1234'), isTrue);
        expect(DtcValidator.isValidDtcFormat('P2999'), isTrue);
        expect(DtcValidator.isValidDtcFormat('P3000'), isTrue);
        
        // Valid Body codes
        expect(DtcValidator.isValidDtcFormat('B0001'), isTrue);
        expect(DtcValidator.isValidDtcFormat('B1500'), isTrue);
        expect(DtcValidator.isValidDtcFormat('B2900'), isTrue);
        expect(DtcValidator.isValidDtcFormat('B3999'), isTrue);
        
        // Valid Chassis codes
        expect(DtcValidator.isValidDtcFormat('C0100'), isTrue);
        expect(DtcValidator.isValidDtcFormat('C1200'), isTrue);
        expect(DtcValidator.isValidDtcFormat('C2500'), isTrue);
        expect(DtcValidator.isValidDtcFormat('C3999'), isTrue);
        
        // Valid Network codes
        expect(DtcValidator.isValidDtcFormat('U0100'), isTrue);
        expect(DtcValidator.isValidDtcFormat('U1234'), isTrue);
        expect(DtcValidator.isValidDtcFormat('U2567'), isTrue);
        expect(DtcValidator.isValidDtcFormat('U3999'), isTrue);
      });

      test('should handle case insensitivity', () {
        expect(DtcValidator.isValidDtcFormat('p0301'), isTrue);
        expect(DtcValidator.isValidDtcFormat('P0301'), isTrue);
        expect(DtcValidator.isValidDtcFormat('b0001'), isTrue);
        expect(DtcValidator.isValidDtcFormat('c1200'), isTrue);
        expect(DtcValidator.isValidDtcFormat('u0100'), isTrue);
      });

      test('should reject invalid formats', () {
        // Wrong length
        expect(DtcValidator.isValidDtcFormat('P030'), isFalse);
        expect(DtcValidator.isValidDtcFormat('P03011'), isFalse);
        expect(DtcValidator.isValidDtcFormat(''), isFalse);
        
        // Invalid starting letter
        expect(DtcValidator.isValidDtcFormat('A0301'), isFalse);
        expect(DtcValidator.isValidDtcFormat('X1234'), isFalse);
        expect(DtcValidator.isValidDtcFormat('Z9999'), isFalse);
        
        // Non-numeric digits
        expect(DtcValidator.isValidDtcFormat('P0A01'), isFalse);
        expect(DtcValidator.isValidDtcFormat('P030X'), isFalse);
        expect(DtcValidator.isValidDtcFormat('PABCD'), isFalse);
        
        // Special characters
        expect(DtcValidator.isValidDtcFormat('P-301'), isFalse);
        expect(DtcValidator.isValidDtcFormat('P0301 '), isFalse);
        expect(DtcValidator.isValidDtcFormat(' P0301'), isFalse);
      });
    });

    group('validateDtcInput', () {
      test('should validate single valid DTC', () {
        final result = DtcValidator.validateDtcInput('P0301');
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301']));
        expect(result.invalidCodes, isEmpty);
        expect(result.error, isNull);
      });

      test('should validate multiple valid DTCs', () {
        final result = DtcValidator.validateDtcInput('P0301, P0420, B0001');
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301', 'P0420', 'B0001']));
        expect(result.invalidCodes, isEmpty);
        expect(result.error, isNull);
      });

      test('should handle mixed valid and invalid DTCs', () {
        final result = DtcValidator.validateDtcInput('P0301, INVALID, B0001, WRONG');
        
        expect(result.isValid, isTrue); // Has some valid codes
        expect(result.validCodes, equals(['P0301', 'B0001']));
        expect(result.invalidCodes, equals(['INVALID', 'WRONG']));
        expect(result.error, isNotNull);
        expect(result.error!.contains('INVALID'), isTrue);
        expect(result.error!.contains('WRONG'), isTrue);
      });

      test('should reject all invalid DTCs', () {
        final result = DtcValidator.validateDtcInput('INVALID, WRONG, ALSO');
        
        expect(result.isValid, isFalse);
        expect(result.validCodes, isEmpty);
        expect(result.invalidCodes, equals(['INVALID', 'WRONG', 'ALSO']));
        expect(result.error, equals('All DTC codes are invalid'));
      });

      test('should handle empty input', () {
        final result = DtcValidator.validateDtcInput('');
        
        expect(result.isValid, isFalse);
        expect(result.error, equals('DTC codes are required'));
      });

      test('should handle whitespace-only input', () {
        final result = DtcValidator.validateDtcInput('   ');
        
        expect(result.isValid, isFalse);
        expect(result.error, equals('DTC codes are required'));
      });

      test('should handle various separators and whitespace', () {
        final result = DtcValidator.validateDtcInput(' P0301 , P0420,B0001,  C1200  ');
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301', 'P0420', 'B0001', 'C1200']));
        expect(result.invalidCodes, isEmpty);
      });

      test('should remove duplicates', () {
        final result = DtcValidator.validateDtcInput('P0301, P0301, P0420, P0301');
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301', 'P0420']));
        expect(result.invalidCodes, isEmpty);
      });

      test('should handle case conversion', () {
        final result = DtcValidator.validateDtcInput('p0301, P0420, b0001');
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301', 'P0420', 'B0001']));
        expect(result.invalidCodes, isEmpty);
      });
    });

    group('getDtcCategory', () {
      test('should return correct categories for valid DTCs', () {
        expect(DtcValidator.getDtcCategory('P0301'), equals('Powertrain - Generic'));
        expect(DtcValidator.getDtcCategory('P1234'), equals('Powertrain - Manufacturer'));
        expect(DtcValidator.getDtcCategory('B0001'), equals('Body - Generic'));
        expect(DtcValidator.getDtcCategory('B1500'), equals('Body - Manufacturer'));
        expect(DtcValidator.getDtcCategory('C0100'), equals('Chassis - Generic'));
        expect(DtcValidator.getDtcCategory('C1200'), equals('Chassis - Manufacturer'));
        expect(DtcValidator.getDtcCategory('U0100'), equals('Network - Generic'));
        expect(DtcValidator.getDtcCategory('U1234'), equals('Network - Manufacturer'));
      });

      test('should return null for invalid DTCs', () {
        expect(DtcValidator.getDtcCategory('INVALID'), isNull);
        expect(DtcValidator.getDtcCategory('P030'), isNull);
        expect(DtcValidator.getDtcCategory('X0301'), isNull);
      });

      test('should handle case insensitivity', () {
        expect(DtcValidator.getDtcCategory('p0301'), equals('Powertrain - Generic'));
        expect(DtcValidator.getDtcCategory('b0001'), equals('Body - Generic'));
      });
    });

    group('getDtcDescription', () {
      test('should return descriptions for common DTCs', () {
        expect(DtcValidator.getDtcDescription('P0301'), 
               equals('Cylinder 1 Misfire Detected'));
        expect(DtcValidator.getDtcDescription('P0420'), 
               equals('Catalyst System Efficiency Below Threshold (Bank 1)'));
        expect(DtcValidator.getDtcDescription('P0171'), 
               equals('System Too Lean (Bank 1)'));
        expect(DtcValidator.getDtcDescription('P0300'), 
               equals('Random/Multiple Cylinder Misfire Detected'));
      });

      test('should return null for unknown DTCs', () {
        expect(DtcValidator.getDtcDescription('P9999'), isNull);
        expect(DtcValidator.getDtcDescription('B9999'), isNull);
        expect(DtcValidator.getDtcDescription('INVALID'), isNull);
      });

      test('should handle case insensitivity', () {
        expect(DtcValidator.getDtcDescription('p0301'), 
               equals('Cylinder 1 Misfire Detected'));
        expect(DtcValidator.getDtcDescription('P0301'), 
               equals('Cylinder 1 Misfire Detected'));
      });
    });

    group('cleanDtcInput', () {
      test('should clean and format input correctly', () {
        expect(DtcValidator.cleanDtcInput('p0301, p0420'), equals('P0301,P0420'));
        expect(DtcValidator.cleanDtcInput(' P0301 , P0420 '), equals('P0301,P0420'));
        expect(DtcValidator.cleanDtcInput('P0301\tP0420\nB0001'), equals('P0301P0420B0001'));
        expect(DtcValidator.cleanDtcInput('P-0301!@#P0420'), equals('P0301P0420'));
      });

      test('should remove invalid characters', () {
        expect(DtcValidator.cleanDtcInput('P0301-P0420*B0001'), equals('P0301P0420B0001'));
        expect(DtcValidator.cleanDtcInput('P0301 & P0420'), equals('P0301P0420'));
      });
    });

    group('parseAllDtcs', () {
      test('should parse and return results for all codes', () {
        final results = DtcValidator.parseAllDtcs('P0301, INVALID, P0420');
        
        expect(results, hasLength(3));
        expect(results[0].code, equals('P0301'));
        expect(results[0].isValid, isTrue);
        expect(results[0].description, isNotNull);
        
        expect(results[1].code, equals('INVALID'));
        expect(results[1].isValid, isFalse);
        expect(results[1].description, isNull);
        
        expect(results[2].code, equals('P0420'));
        expect(results[2].isValid, isTrue);
        expect(results[2].description, isNotNull);
      });

      test('should return empty list for empty input', () {
        final results = DtcValidator.parseAllDtcs('');
        expect(results, isEmpty);
      });

      test('should handle whitespace properly', () {
        final results = DtcValidator.parseAllDtcs(' P0301 , , P0420 ');
        
        expect(results, hasLength(2));
        expect(results[0].code, equals('P0301'));
        expect(results[1].code, equals('P0420'));
      });
    });

    group('isEngineRelated', () {
      test('should identify engine-related DTCs', () {
        expect(DtcValidator.isEngineRelated('P0301'), isTrue);
        expect(DtcValidator.isEngineRelated('P0420'), isTrue);
        expect(DtcValidator.isEngineRelated('P0171'), isTrue);
        expect(DtcValidator.isEngineRelated('P0999'), isTrue);
      });

      test('should reject non-engine DTCs', () {
        expect(DtcValidator.isEngineRelated('P1234'), isFalse); // Manufacturer code
        expect(DtcValidator.isEngineRelated('B0001'), isFalse); // Body code
        expect(DtcValidator.isEngineRelated('C1200'), isFalse); // Chassis code
        expect(DtcValidator.isEngineRelated('U0100'), isFalse); // Network code
        expect(DtcValidator.isEngineRelated('INVALID'), isFalse); // Invalid
      });
    });

    group('isTransmissionRelated', () {
      test('should identify transmission-related DTCs', () {
        expect(DtcValidator.isTransmissionRelated('P0700'), isTrue);
        expect(DtcValidator.isTransmissionRelated('P0715'), isTrue);
        expect(DtcValidator.isTransmissionRelated('P0720'), isTrue);
        expect(DtcValidator.isTransmissionRelated('P0740'), isTrue);
        expect(DtcValidator.isTransmissionRelated('P0750'), isTrue);
        expect(DtcValidator.isTransmissionRelated('P0799'), isTrue);
      });

      test('should reject non-transmission DTCs', () {
        expect(DtcValidator.isTransmissionRelated('P0301'), isFalse);
        expect(DtcValidator.isTransmissionRelated('P0420'), isFalse);
        expect(DtcValidator.isTransmissionRelated('B0001'), isFalse);
        expect(DtcValidator.isTransmissionRelated('INVALID'), isFalse);
      });
    });

    group('getSuggestedRelatedDtcs', () {
      test('should suggest related misfire codes', () {
        final suggestions = DtcValidator.getSuggestedRelatedDtcs('P0301');
        expect(suggestions, contains('P0300'));
      });

      test('should suggest bank equivalents for fuel system codes', () {
        final suggestions1 = DtcValidator.getSuggestedRelatedDtcs('P0171');
        expect(suggestions1, contains('P0174'));
        expect(suggestions1, contains('P0175'));
        
        final suggestions2 = DtcValidator.getSuggestedRelatedDtcs('P0172');
        expect(suggestions2, contains('P0174'));
        expect(suggestions2, contains('P0175'));
      });

      test('should suggest catalyst codes for O2 sensor issues', () {
        final suggestions = DtcValidator.getSuggestedRelatedDtcs('P0133');
        expect(suggestions, contains('P0420'));
        expect(suggestions, contains('P0430'));
      });

      test('should not suggest the same code', () {
        final suggestions = DtcValidator.getSuggestedRelatedDtcs('P0300');
        expect(suggestions, isNot(contains('P0300')));
      });

      test('should return empty list for codes without suggestions', () {
        final suggestions = DtcValidator.getSuggestedRelatedDtcs('B0001');
        expect(suggestions, isEmpty);
      });
    });

    group('DtcValidationResult', () {
      test('should create valid result correctly', () {
        final result = DtcValidationResult.valid(['P0301', 'P0420']);
        
        expect(result.isValid, isTrue);
        expect(result.validCodes, equals(['P0301', 'P0420']));
        expect(result.invalidCodes, isEmpty);
        expect(result.error, isNull);
        expect(result.hasValidCodes, isTrue);
        expect(result.hasInvalidCodes, isFalse);
        expect(result.totalCodes, equals(2));
      });

      test('should create invalid result correctly', () {
        final result = DtcValidationResult.invalid('Test error');
        
        expect(result.isValid, isFalse);
        expect(result.validCodes, isEmpty);
        expect(result.invalidCodes, isEmpty);
        expect(result.error, equals('Test error'));
        expect(result.hasValidCodes, isFalse);
        expect(result.hasInvalidCodes, isFalse);
        expect(result.totalCodes, equals(0));
      });

      test('should create mixed result correctly', () {
        final result = DtcValidationResult.mixed(['P0301'], ['INVALID']);
        
        expect(result.isValid, isTrue); // Has valid codes
        expect(result.validCodes, equals(['P0301']));
        expect(result.invalidCodes, equals(['INVALID']));
        expect(result.error, isNotNull);
        expect(result.hasValidCodes, isTrue);
        expect(result.hasInvalidCodes, isTrue);
        expect(result.totalCodes, equals(2));
      });

      test('should generate correct summaries', () {
        final valid = DtcValidationResult.valid(['P0301']);
        expect(valid.summary, equals('1 valid DTC code'));
        
        final validMultiple = DtcValidationResult.valid(['P0301', 'P0420']);
        expect(validMultiple.summary, equals('2 valid DTC codes'));
        
        final invalid = DtcValidationResult.invalid('Test', invalidCodes: ['BAD']);
        expect(invalid.summary, equals('1 invalid DTC code'));
        
        final mixed = DtcValidationResult.mixed(['P0301'], ['BAD', 'WORSE']);
        expect(mixed.summary, equals('1 valid, 2 invalid'));
        
        final empty = DtcValidationResult.valid([]);
        expect(empty.summary, equals('No DTC codes entered'));
      });
    });

    group('DtcParseResult', () {
      test('should create result correctly', () {
        final result = DtcParseResult(
          code: 'P0301',
          isValid: true,
          description: 'Cylinder 1 Misfire Detected',
          category: 'Powertrain - Generic',
        );
        
        expect(result.code, equals('P0301'));
        expect(result.isValid, isTrue);
        expect(result.description, equals('Cylinder 1 Misfire Detected'));
        expect(result.category, equals('Powertrain - Generic'));
        expect(result.hasDescription, isTrue);
        expect(result.displayText, equals('P0301 - Cylinder 1 Misfire Detected'));
      });

      test('should handle missing description', () {
        final result = DtcParseResult(
          code: 'P9999',
          isValid: true,
          category: 'Powertrain - Generic',
        );
        
        expect(result.hasDescription, isTrue); // Has category
        expect(result.displayText, equals('P9999 - Powertrain - Generic'));
      });

      test('should handle no description or category', () {
        final result = DtcParseResult(
          code: 'INVALID',
          isValid: false,
        );
        
        expect(result.hasDescription, isFalse);
        expect(result.displayText, equals('INVALID'));
      });
    });

    group('Integration Tests', () {
      test('should handle real-world DTC input scenarios', () {
        // Scenario 1: User enters common engine codes
        final result1 = DtcValidator.validateDtcInput('P0301, P0302, P0420');
        expect(result1.isValid, isTrue);
        expect(result1.validCodes, hasLength(3));
        expect(result1.validCodes, contains('P0301'));
        expect(result1.validCodes, contains('P0302'));
        expect(result1.validCodes, contains('P0420'));
        
        // Scenario 2: User makes typing mistakes
        final result2 = DtcValidator.validateDtcInput('P301, P0420, B001');
        expect(result2.isValid, isTrue); // Has some valid codes
        expect(result2.validCodes, equals(['P0420']));
        expect(result2.invalidCodes, equals(['P301', 'B001']));
        
        // Scenario 3: User enters with various formatting
        final result3 = DtcValidator.validateDtcInput(' p0301 , P0420,B0001  ');
        expect(result3.isValid, isTrue);
        expect(result3.validCodes, equals(['P0301', 'P0420', 'B0001']));
        
        // Scenario 4: User enters mixed system codes
        final result4 = DtcValidator.validateDtcInput('P0301, B0001, C1200, U0100');
        expect(result4.isValid, isTrue);
        expect(result4.validCodes, hasLength(4));
        expect(DtcValidator.isEngineRelated(result4.validCodes[0]), isTrue);
      });

      test('should provide helpful descriptions for common codes', () {
        final result = DtcValidator.validateDtcInput('P0301, P0420, P0171');
        final parseResults = DtcValidator.parseAllDtcs('P0301, P0420, P0171');
        
        for (final parseResult in parseResults) {
          expect(parseResult.isValid, isTrue);
          expect(parseResult.hasDescription, isTrue);
          expect(parseResult.description, isNotNull);
        }
        
        // Check specific descriptions
        final p0301 = parseResults.firstWhere((r) => r.code == 'P0301');
        expect(p0301.description, contains('Cylinder 1 Misfire'));
        
        final p0420 = parseResults.firstWhere((r) => r.code == 'P0420');
        expect(p0420.description, contains('Catalyst System'));
        
        final p0171 = parseResults.firstWhere((r) => r.code == 'P0171');
        expect(p0171.description, contains('System Too Lean'));
      });

      test('should handle edge cases gracefully', () {
        // Empty strings and whitespace
        expect(() => DtcValidator.validateDtcInput(''), returnsNormally);
        expect(() => DtcValidator.validateDtcInput('   '), returnsNormally);
        expect(() => DtcValidator.validateDtcInput(',,,'), returnsNormally);
        
        // Very long input
        final longInput = List.generate(100, (i) => 'P${i.toString().padLeft(4, '0')}').join(', ');
        expect(() => DtcValidator.validateDtcInput(longInput), returnsNormally);
        
        // Special characters
        expect(() => DtcValidator.validateDtcInput('P0301!@#\$%'), returnsNormally);
        expect(() => DtcValidator.validateDtcInput('P0301\nP0420\tB0001'), returnsNormally);
      });
    });
  });
}
