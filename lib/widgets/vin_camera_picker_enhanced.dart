import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:io';
import '../utils/app_theme.dart';
import '../services/vin_camera_service.dart';
import '../services/vin_decoder_service.dart';
import '../models/vehicle.dart';
import '../utils/vin_validator.dart';
import '../l10n/app_localizations.dart';

class VinCameraPickerEnhanced extends ConsumerStatefulWidget {
  final String? currentVIN;
  final Function(String, Vehicle?) onVinCaptured;
  final VoidCallback onCancel;

  const VinCameraPickerEnhanced({
    super.key,
    this.currentVIN,
    required this.onVinCaptured,
    required this.onCancel,
  });

  @override
  ConsumerState<VinCameraPickerEnhanced> createState() =>
      _VinCameraPickerEnhancedState();
}

class _VinCameraPickerEnhancedState
    extends ConsumerState<VinCameraPickerEnhanced> {
  final TextEditingController _manualInputController = TextEditingController();
  final VinCameraService _cameraService = VinCameraService();
  bool _isProcessing = false;
  String? _errorMessage;
  Vehicle? _decodedVehicle;
  bool _isDecoding = false;

  @override
  void initState() {
    super.initState();
    if (widget.currentVIN != null) {
      _manualInputController.text = widget.currentVIN!;
      _decodeVIN(widget.currentVIN!);
    }
    _manualInputController.addListener(_onManualInputChanged);
  }

  @override
  void dispose() {
    _manualInputController.removeListener(_onManualInputChanged);
    _manualInputController.dispose();
    _cameraService.dispose();
    super.dispose();
  }

  void _onManualInputChanged() {
    final text = _manualInputController.text.trim();
    if (text.length == 17) {
      // Valid VIN length, decode it
      _decodeVIN(text);
    } else {
      // Clear decoded vehicle if VIN is incomplete
      if (_decodedVehicle != null) {
        setState(() {
          _decodedVehicle = null;
        });
      }
    }
  }

  Future<void> _decodeVIN(String vin) async {
    if (vin.length != 17) return;

    final validation = VinValidator.validateFormat(vin);
    if (!validation.isValid) {
      setState(() {
        _errorMessage = validation.error;
        _decodedVehicle = null;
      });
      return;
    }

    setState(() {
      _isDecoding = true;
      _errorMessage = null;
    });

    try {
      final result = await VinDecoderService.decodeVin(vin);
      if (result.isSuccess && result.vehicle != null) {
        setState(() {
          _decodedVehicle = result.vehicle;
          _isDecoding = false;
        });
      } else {
        setState(() {
          _errorMessage = result.error ?? 'Failed to decode VIN';
          _decodedVehicle = null;
          _isDecoding = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to decode VIN';
        _decodedVehicle = null;
        _isDecoding = false;
      });
    }
  }

  Future<void> _handleManualEntry() async {
    final vin = _manualInputController.text.trim().toUpperCase();

    if (vin.isEmpty) {
      _showNativeAlert('Please enter a VIN');
      return;
    }

    final validation = VinValidator.validateFormat(vin);
    if (!validation.isValid) {
      _showNativeAlert(validation.error ?? 'Invalid VIN');
      return;
    }

    widget.onVinCaptured(vin, _decodedVehicle);
  }

  Future<void> _pickFromCamera() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final vin = await _cameraService.captureVinFromCamera();

      if (vin == null) {
        // User cancelled
        setState(() => _isProcessing = false);
        return;
      }

      if (vin.isEmpty) {
        setState(() {
          _errorMessage =
              'No VIN detected in image. Try again or enter manually.';
          _isProcessing = false;
        });
        return;
      }

      // Decode VIN first
      final result = await VinDecoderService.decodeVin(vin);
      if (result.isSuccess && result.vehicle != null) {
        widget.onVinCaptured(vin, result.vehicle);
      } else {
        widget.onVinCaptured(vin, null);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error processing image: ${e.toString()}';
        _isProcessing = false;
      });
    }
  }

  Future<void> _pickFromGallery() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final vin = await _cameraService.pickVinFromGallery();

      if (vin == null) {
        // User cancelled
        setState(() => _isProcessing = false);
        return;
      }

      if (vin.isEmpty) {
        setState(() {
          _errorMessage =
              'No VIN detected in photo. Try a clearer image or enter manually.';
          _isProcessing = false;
        });
        return;
      }

      // Decode VIN first
      final result = await VinDecoderService.decodeVin(vin);
      if (result.isSuccess && result.vehicle != null) {
        widget.onVinCaptured(vin, result.vehicle);
      } else {
        widget.onVinCaptured(vin, null);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error processing image: ${e.toString()}';
        _isProcessing = false;
      });
    }
  }

  void _showNativeAlert(String message) {
    final l10n = AppLocalizations.of(context)!;
    if (Platform.isIOS) {
      showCupertinoDialog(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(l10n.invalidVinTitle),
          content: Text(message),
          actions: [
            CupertinoDialogAction(
              child: Text(l10n.ok),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.invalidVinTitle),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.ok),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bool isValidVIN = _manualInputController.text.trim().length == 17;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: AppTheme.lightGray,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title
              Text(
                l10n.scanVinTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.takePhotoOrSelect,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.mediumGray,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Show vehicle info or tips
              if (_decodedVehicle != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.techBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.techBlue.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.directions_car,
                            color: AppTheme.techBlue.withOpacity(0.8),
                            size: 26,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.vehicleIdentifiedLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.techBlue.withOpacity(0.8),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_decodedVehicle!.year} ${_decodedVehicle!.make} ${_decodedVehicle!.model}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.charcoal,
                        ),
                      ),
                      if (_decodedVehicle!.engine != null)
                        Text(
                          _decodedVehicle!.engine!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                    ],
                  ),
                )
              else if (_isDecoding)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundGray,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.decodingVin,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.mediumGray,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.techBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.lightbulb_outline,
                            color: AppTheme.techBlue.withOpacity(0.8),
                            size: 26,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.tipsForBestResults,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.techBlue.withOpacity(0.8),
                              fontSize: 14,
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

              const SizedBox(height: 20),

              // Manual input field
              if (!_isProcessing) ...[
                TextField(
                  controller: _manualInputController,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: l10n.orEnterCodeManually,
                    hintStyle: const TextStyle(color: AppTheme.mediumGray),
                    filled: true,
                    fillColor: AppTheme.backgroundGray,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppTheme.lightGray),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppTheme.lightGray),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.mychanicBlue,
                        width: 2,
                      ),
                    ),
                    suffixIcon: isValidVIN
                        ? Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: TextButton(
                              onPressed: _decodedVehicle != null
                                  ? _handleManualEntry
                                  : null,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                l10n.confirm,
                                style: TextStyle(
                                  color: _decodedVehicle != null
                                      ? Colors.black
                                      : AppTheme.mediumGray,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) =>
                      _decodedVehicle != null ? _handleManualEntry() : null,
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
              ],

              // Error message
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.errorRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppTheme.errorRed,
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: AppTheme.errorRed,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Action buttons
              if (_isProcessing)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else ...[
                // Take Photo button
                ElevatedButton.icon(
                  onPressed: _pickFromCamera,
                  icon: const Icon(Icons.camera_alt, color: AppTheme.pureWhite),
                  label: Text(
                    l10n.takePhoto,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.pureWhite,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.mychanicBlue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
                const SizedBox(height: 12),

                // Choose from Library button
                OutlinedButton.icon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(
                    Icons.photo_library,
                    color: AppTheme.mychanicBlue,
                  ),
                  label: Text(
                    l10n.chooseFromLibrary,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mychanicBlue,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(
                      color: AppTheme.mychanicBlue,
                      width: 2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Cancel button
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(
                    l10n.cancel,
                    style: const TextStyle(
                      color: AppTheme.mediumGray,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, color: AppTheme.mediumGray),
            ),
          ),
        ],
      ),
    );
  }
}
