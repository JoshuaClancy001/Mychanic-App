import 'package:flutter/material.dart';
import '../services/vin_camera_service.dart';
import '../utils/app_theme.dart';
import '../l10n/app_localizations.dart';
import 'vin_camera_scanner.dart';

/// Widget that provides camera and gallery options for VIN scanning
/// Uses native iOS permission dialogs (like Instagram, Snapchat)
class VinCameraPicker extends StatefulWidget {
  final Function(String vin) onVinCaptured;
  final VoidCallback onCancel;

  const VinCameraPicker({
    Key? key,
    required this.onVinCaptured,
    required this.onCancel,
  }) : super(key: key);

  @override
  State<VinCameraPicker> createState() => _VinCameraPickerState();
}

class _VinCameraPickerState extends State<VinCameraPicker> {
  final VinCameraService _cameraService = VinCameraService();
  final TextEditingController _manualInputController = TextEditingController();
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void dispose() {
    _cameraService.dispose();
    _manualInputController.dispose();
    super.dispose();
  }

  void _handleManualEntry() {
    final code = _manualInputController.text.trim();
    if (code.isNotEmpty) {
      widget.onVinCaptured(code);
    }
  }

  Future<void> _handleCameraCapture() async {
    // Launch the in-app camera scanner
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => VinCameraScannerStandalone(
          onVinCaptured: (vin) => Navigator.of(context).pop(vin),
          onCancel: () => Navigator.of(context).pop(),
        ),
      ),
    );

    if (result != null) {
      // VIN was captured by the scanner
      widget.onVinCaptured(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              Text(
                l10n.scanVinTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),

              // Description
              Text(
                l10n.takePhotoOrSelect,
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // Pro tips for better scanning
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline,
                          color: Colors.blue[700],
                          size: 26,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.tipsForBestResults,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[900],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildTip(l10n.tipFillFrame),
                    _buildTip(l10n.tipWorksInLighting),
                    _buildTip(l10n.tipOkIfAngled),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Error message
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.red[700],
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red[700],
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Processing indicator
              if (_isProcessing) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  l10n.processingImage,
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 32),
              ],

              // Manual input field
              if (!_isProcessing) ...[
                TextField(
                  controller: _manualInputController,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: l10n.orEnterCodeManually,
                    hintStyle: const TextStyle(fontSize: 14),
                    filled: true,
                    fillColor: Colors.grey[50],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.techBlue,
                        width: 2,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    suffixIcon: IconButton(
                      onPressed: _handleManualEntry,
                      icon: const Icon(
                        Icons.check_circle,
                        color: AppTheme.techBlue,
                      ),
                      tooltip: l10n.submitButton,
                    ),
                  ),
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _handleManualEntry(),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
              ],

              // Camera button
              if (!_isProcessing)
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _handleCameraCapture,
                    icon: const Icon(Icons.camera_alt, size: 26),
                    label: Text(
                      l10n.scanVinWithCameraButton,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.mychanicBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),

              if (!_isProcessing) const SizedBox(height: 12),

              // Cancel button
              if (!_isProcessing)
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(
                    l10n.cancel,
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: TextStyle(
              fontSize: 13,
              color: Colors.blue[700],
              height: 1.3,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: Colors.blue[800],
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
