import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'loki_service.dart';
import 'api_client.dart';

/// Service for capturing VIN images from camera or gallery.
/// Uses the Mychanic API to proxy OpenAI Vision — no keys on device.
class VinCameraService {
  final ImagePicker _picker = ImagePicker();

  static const _vinPrompt =
      '''You are an expert OCR system for mechanics working in vehicle garages. Extract the VIN (Vehicle Identification Number) from this image.

VIN SPECIFICATIONS:
- EXACTLY 17 characters long
- Uses: A-Z (excluding I, O, Q) and digits 0-9
- Never contains: I, O, or Q (to avoid confusion with 1, 0)
- Format: continuous string, no spaces/hyphens

COMMON VIN LOCATIONS:
- Driver\'s side dashboard (visible through windshield)
- Driver\'s side door jamb sticker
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

OUTPUT: Return ONLY the 17-character VIN with no spaces, punctuation, or explanation. If truly impossible to find ANY 17-character code, return "NONE".''';

  Future<String?> captureVinFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 2400,
        maxHeight: 1600,
        imageQuality: 90,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (image == null) return null;
      return await _extractVinFromImage(image.path);
    } catch (e) {
      rethrow;
    }
  }

  Future<String?> pickVinFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 1600,
        imageQuality: 90,
      );
      if (image == null) return null;
      return await _extractVinFromImage(image.path);
    } catch (e) {
      rethrow;
    }
  }

  Future<String?> captureVinFromImagePath(String imagePath) async {
    try {
      return await _extractVinFromImage(imagePath);
    } catch (e) {
      rethrow;
    }
  }

  Future<String?> _extractVinFromImage(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    int imageSizeBytes = 0;

    try {
      final imageBytes = await File(imagePath).readAsBytes();
      imageSizeBytes = imageBytes.length;
      final base64Image = base64Encode(imageBytes);

      final data = await ApiClient.instance.post(
        '/api/mobile/ai/vin',
        body: {
          'imageBase64': base64Image,
          'model': 'gpt-4o',
          'detail': 'high',
          'prompt': _vinPrompt,
          'maxTokens': 100,
        },
      );

      stopwatch.stop();
      final vin = data['vin'] as String?;

      LokiService.instance.logVinExtraction(
        result: vin != null && vin.isNotEmpty ? 'success' : 'none_response',
        imageSizeBytes: imageSizeBytes,
        responseTimeMs: stopwatch.elapsedMilliseconds,
      );

      return (vin != null && vin.isNotEmpty) ? vin : '';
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

  void dispose() {}
}
