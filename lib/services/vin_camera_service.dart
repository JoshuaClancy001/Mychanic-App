import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import '../services/loki_service.dart';
import '../utils/environment_config.dart';

/// Service for capturing VIN images from camera or gallery
/// Uses OpenAI Vision API (gpt-4o-mini) for fast, accurate VIN extraction
class VinCameraService {
  final ImagePicker _picker = ImagePicker();
  final Dio _dio = _createDio();

  static Dio _createDio() {
    final dio = Dio();

    dio.options = BaseOptions(
      baseUrl: 'https://api.openai.com/v1',
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 60),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${EnvironmentConfig.openAIApiKey}',
      },
    );

    return dio;
  }

  /// Capture image from camera and extract VIN using OpenAI Vision
  /// Returns the extracted VIN or null if cancelled/no VIN found
  Future<String?> captureVinFromCamera() async {
    try {
      // Launch camera with optimized settings for text recognition
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 2400, // Higher resolution for better text recognition
        maxHeight: 1600,
        imageQuality: 90, // Higher quality for OCR accuracy
        preferredCameraDevice:
            CameraDevice.rear, // Back camera for VIN scanning
      );

      if (image == null) {
        // User cancelled
        return null;
      }

      // Extract VIN using OpenAI Vision API (fast!)
      return await _extractVinFromImage(image.path);
    } catch (e) {
      rethrow;
    }
  }

  /// Pick image from gallery and extract VIN using OpenAI Vision
  /// Returns the extracted VIN or null if cancelled/no VIN found
  Future<String?> pickVinFromGallery() async {
    try {
      // Launch photo gallery
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400, // Higher resolution for better text recognition
        maxHeight: 1600,
        imageQuality: 90, // Higher quality for OCR accuracy
      );

      if (image == null) {
        // User cancelled
        return null;
      }

      // Extract VIN using OpenAI Vision API (fast!)
      return await _extractVinFromImage(image.path);
    } catch (e) {
      rethrow;
    }
  }

  /// Process VIN from an image path (used by in-app camera scanner)
  /// Returns the extracted VIN or empty string if no VIN found
  Future<String?> captureVinFromImagePath(String imagePath) async {
    try {
      return await _extractVinFromImage(imagePath);
    } catch (e) {
      rethrow;
    }
  }

  /// Extract VIN from image using OpenAI Vision API
  /// This is FAST - typically responds in 1-2 seconds!
  Future<String?> _extractVinFromImage(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    int imageSizeBytes = 0;

    try {
      // Read image and convert to base64
      final imageBytes = await File(imagePath).readAsBytes();
      imageSizeBytes = imageBytes.length;
      final base64Image = base64Encode(imageBytes);

      // Call OpenAI Vision API (gpt-4o)
      final response = await _dio.post(
        '/chat/completions',
        data: {
          'model': 'gpt-4o',
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text':
                      '''You are an expert OCR system for mechanics working in vehicle garages. Extract the VIN (Vehicle Identification Number) from this image.

VIN SPECIFICATIONS:
- EXACTLY 17 characters long
- Uses: A-Z (excluding I, O, Q) and digits 0-9
- Never contains: I, O, or Q (to avoid confusion with 1, 0)
- Format: continuous string, no spaces/hyphens

COMMON VIN LOCATIONS:
- Driver's side dashboard (visible through windshield)
- Driver's side door jamb sticker
- Under hood on engine block
- Vehicle registration/insurance card
- Metal plate or printed sticker

HANDLE CHALLENGING CONDITIONS:
- Overexposed/bright images with glare - squint and look harder
- Dark/underexposed images - focus on any visible text
- Partial shadows or dirt - read through the obstruction
- Angled or distorted text - mentally straighten it
- Worn or faded text - use context clues
- Reflections on metal/glass - ignore reflections, find actual text
- Multiple numbers on label - VIN is the 17-character one

CRITICAL: Try your absolute best to find the VIN even in difficult conditions. Mechanics need this to work in real garages with poor lighting, grease, and challenging angles.

OUTPUT: Return ONLY the 17-character VIN with no spaces, punctuation, or explanation. If truly impossible to find ANY 17-character code, return "NONE".''',
                },
                {
                  'type': 'image_url',
                  'image_url': {
                    'url': 'data:image/jpeg;base64,$base64Image',
                    'detail':
                        'high', // High detail for better OCR in difficult lighting
                  },
                },
              ],
            },
          ],
          'max_tokens': 100, // Allow more tokens for better extraction
          'temperature': 0.0, // Deterministic output for accuracy
        },
      );

      // Extract VIN from response
      final content =
          response.data['choices'][0]['message']['content'] as String;

      // Clean and extract VIN - handle various response formats
      String cleanedVin = content.trim().toUpperCase();

      // Remove common prefixes/labels
      cleanedVin = cleanedVin.replaceAll(RegExp(r'VIN:?\s*'), '');
      cleanedVin = cleanedVin.replaceAll(RegExp(r'V\.I\.N\.?:?\s*'), '');

      // Extract exactly 17 alphanumeric characters (excluding I, O, Q)
      final vinMatch = RegExp(r'[A-HJ-NPR-Z0-9]{17}').firstMatch(cleanedVin);

      if (vinMatch != null) {
        stopwatch.stop();
        LokiService.instance.logVinExtraction(
          result: 'success',
          imageSizeBytes: imageSizeBytes,
          responseTimeMs: stopwatch.elapsedMilliseconds,
        );
        return vinMatch.group(0)!;
      }

      stopwatch.stop();
      if (cleanedVin == 'NONE' ||
          cleanedVin.contains('CANNOT') ||
          cleanedVin.contains('NO VIN')) {
        LokiService.instance.logVinExtraction(
          result: 'none_response',
          imageSizeBytes: imageSizeBytes,
          responseTimeMs: stopwatch.elapsedMilliseconds,
          rawModelOutput: content,
        );
        return '';
      }

      LokiService.instance.logVinExtraction(
        result: 'no_match',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        rawModelOutput: content,
      );
      return '';
    } catch (e) {
      stopwatch.stop();
      LokiService.instance.logVinExtraction(
        result: 'error',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
        errorMessage: e.toString(),
      );
      rethrow;
    }
  }

  /// Clean up resources
  void dispose() {
    // Image picker doesn't need disposal
    // OpenAI service uses Dio which is stateless
  }
}
