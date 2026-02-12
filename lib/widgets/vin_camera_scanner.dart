import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/vin_camera_service.dart';
import '../utils/app_theme.dart';

/// Wrapper for VinCameraScanner that works as a full-screen route
class VinCameraScannerStandalone extends StatelessWidget {
  final Function(String vin) onVinCaptured;
  final VoidCallback onCancel;

  const VinCameraScannerStandalone({
    Key? key,
    required this.onVinCaptured,
    required this.onCancel,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return VinCameraScanner(onVinCaptured: onVinCaptured, onCancel: onCancel);
  }
}

/// In-app camera scanner with a narrow scanning window for VIN detection
class VinCameraScanner extends StatefulWidget {
  final Function(String vin) onVinCaptured;
  final VoidCallback onCancel;

  const VinCameraScanner({
    Key? key,
    required this.onVinCaptured,
    required this.onCancel,
  }) : super(key: key);

  @override
  State<VinCameraScanner> createState() => _VinCameraScannerState();
}

class _VinCameraScannerState extends State<VinCameraScanner>
    with WidgetsBindingObserver {
  late CameraController _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  String? _errorMessage;
  final VinCameraService _cameraService = VinCameraService();
  List<CameraDescription>? _cameras;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() {
          _errorMessage = 'No cameras available on this device';
        });
        return;
      }

      // Use rear camera for VIN scanning
      final rearCamera = _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _cameraController = CameraController(
        rearCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _cameraController.initialize();

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to initialize camera: ${e.toString()}';
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController cameraController = _cameraController;

    if (!_isCameraInitialized || !cameraController.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      cameraController.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController.dispose();
    _cameraService.dispose();
    super.dispose();
  }

  Future<void> _captureAndProcess() async {
    if (!_isCameraInitialized || _isProcessing) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final image = await _cameraController.takePicture();

      // Extract VIN using OpenAI Vision API
      final vin = await _cameraService.captureVinFromImagePath(image.path);

      if (vin == null) {
        // User cancelled, shouldn't happen here
        if (mounted) {
          setState(() {
            _isProcessing = false;
          });
        }
      } else if (vin.isEmpty) {
        // No VIN found
        if (mounted) {
          setState(() {
            _errorMessage =
                'No VIN found. Try: Get closer, avoid glare, or make sure the label is in focus.';
            _isProcessing = false;
          });
        }
      } else {
        // VIN found!
        widget.onVinCaptured(vin);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Camera error: ${e.toString()}';
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: widget.onCancel,
        ),
        title: const Text('Scan VIN', style: TextStyle(color: Colors.white)),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Camera preview
          if (_isCameraInitialized)
            CameraPreview(_cameraController)
          else
            Container(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      const CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                  ],
                ),
              ),
            ),

          // Scanning overlay with narrow rectangle
          if (_isCameraInitialized)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Top dark area
                  Expanded(
                    flex: 2,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.6),
                    ),
                  ),

                  // Scanning window frame
                  Row(
                    children: [
                      // Left dark area
                      Expanded(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.6),
                        ),
                      ),

                      // Scanning box
                      Container(
                        width: 280,
                        height: 100,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppTheme.techBlue,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Corner indicators
                            Expanded(
                              child: Stack(
                                children: [
                                  // Top-left corner
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                          left: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Top-right corner
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                          right: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Bottom-left corner
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                          left: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Bottom-right corner
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                          right: BorderSide(
                                            color: AppTheme.techBlue,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Scanning line animation
                                  Center(
                                    child: Container(
                                      height: 2,
                                      width: 240,
                                      color: AppTheme.techBlue.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Right dark area
                      Expanded(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),

                  // Bottom dark area with instructions
                  Expanded(
                    flex: 2,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Position the VIN label\ninside the frame',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Processing overlay
          if (_isProcessing)
            Container(
              color: Colors.black.withValues(alpha: 0.7),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Processing VIN...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),

          // Error message
          if (_errorMessage != null && !_isProcessing)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.red.withValues(alpha: 0.9),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _errorMessage = null;
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: _isCameraInitialized && !_isProcessing
          ? FloatingActionButton(
              onPressed: _captureAndProcess,
              backgroundColor: AppTheme.techBlue,
              child: const Icon(Icons.camera_alt, color: Colors.white),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
