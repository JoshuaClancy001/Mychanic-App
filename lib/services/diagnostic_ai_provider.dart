import 'package:mychanic/services/diagnostic_ai_service.dart';
import 'package:mychanic/services/mock_diagnostic_ai_service.dart';
import 'package:mychanic/services/real_diagnostic_ai_service.dart';

/// Configuration for which AI service to use
enum DiagnosticAIMode {
  mock, // Use mock service for testing/development
  real, // Use real AI service (costs money)
}

/// Provider that returns the appropriate AI service based on mode
class DiagnosticAIProvider {
  static DiagnosticAIMode _mode = DiagnosticAIMode.mock; // Default to mock
  static DiagnosticAIService? _serviceInstance;

  /// Get the current AI service mode
  static DiagnosticAIMode get currentMode => _mode;

  /// Switch between mock and real AI services
  static void setMode(DiagnosticAIMode mode) {
    if (_mode != mode) {
      _mode = mode;
      _serviceInstance = null; // Force recreation of service
    }
  }

  /// Get the appropriate AI service based on current mode
  static DiagnosticAIService getService() {
    _serviceInstance ??= _createService();
    return _serviceInstance!;
  }

  /// Force recreation of the service instance
  static void reset() {
    _serviceInstance = null;
  }

  static DiagnosticAIService _createService() {
    switch (_mode) {
      case DiagnosticAIMode.mock:
        return MockDiagnosticAIService();
      case DiagnosticAIMode.real:
        return RealDiagnosticAIService();
    }
  }
}
