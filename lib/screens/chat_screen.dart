import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import '../l10n/app_localizations.dart';
import '../utils/app_router.dart';
import '../utils/app_theme.dart';
import '../utils/environment_config.dart';
import '../providers/auth_provider.dart';
import '../providers/session_history_provider.dart';
import '../providers/language_provider.dart';
import '../providers/vin_provider.dart';
import '../providers/dtc_provider.dart';
import '../widgets/vin_camera_picker_enhanced.dart';
import '../widgets/typing_text_animation.dart';
import '../models/vehicle.dart';
import '../models/diagnostic_session.dart';
import '../models/diagnostic_step.dart';
import '../models/enums.dart';
import '../models/chat_message.dart';
import '../services/supabase_service.dart';
import '../services/loki_service.dart';
import 'package:uuid/uuid.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String? sessionId; // Optional session ID to load previous session
  final Vehicle? initialVehicle; // Vehicle info from previous screen
  final List<String>? initialDtcCodes; // DTC codes from previous screen
  final String? initialSymptoms; // Symptoms from previous screen

  const ChatScreen({
    super.key,
    this.sessionId,
    this.initialVehicle,
    this.initialDtcCodes,
    this.initialSymptoms,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _inputScrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _hasText = false;
  bool _isLoading = false;
  bool _isLoadingSession = false; // Track if we're loading an existing session
  bool _isSessionCompleted = false; // Track if session is completed
  String? _capturedVIN;
  Vehicle? _decodedVehicle;
  List<String> _activeSteps =
      []; // Tracks which diagnostic steps the mechanic is currently working on
  bool _isStepsDropdownExpanded =
      false; // Tracks if the active steps dropdown is expanded
  Map<String, String?> _stepRatings =
      {}; // Stores step ratings: {stepText: 'helpful' / 'not_applicable' / 'not_helpful' / null}

  // Session tracking for Supabase
  String? _sessionId; // UUID for the diagnostic session
  DateTime? _sessionStartTime; // When the session began
  bool _sessionUploadedToSupabase =
      false; // Track if session exists in Supabase
  final SupabaseService _supabaseService = SupabaseService();
  String _sessionTitle = 'Mychanic'; // Session title for AppBar
  bool _shouldAnimateTitle =
      false; // Whether to animate title (true for new titles)

  // Pagination state
  bool _isLoadingMoreMessages = false; // Loading older messages
  bool _hasMoreMessages = true; // More messages available to load
  static const int _messagesPerPage = 50; // Load 50 messages at a time

  // Industry standard: Batch save pattern for chat messages
  Timer? _batchSaveTimer;
  bool _hasUnsavedMessages = false;
  static const Duration _batchSaveInterval = Duration(
    seconds: 30,
  ); // Auto-save every 30s

  // Image attachment feature
  final List<File> _selectedImages = []; // Selected images to attach
  final ImagePicker _imagePicker = ImagePicker();
  bool _isUploadingImages = false; // Track image upload state

  // Manual vehicle info storage for persistence
  String? _manualVin;
  String? _manualYear;
  String? _manualMake;
  String? _manualModel;
  String? _manualEngine;
  String? _manualMileage;
  String? _manualDtcCodes; // Store manually entered DTC codes
  String? _manualSymptoms; // Store manually entered symptoms

  @override
  void initState() {
    super.initState();

    // Set loading state if resuming an existing session
    if (widget.sessionId != null) {
      _isLoadingSession = true;
    }

    // Industry standard: Only load if resuming a session (don't reload on every navigation)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      // Check if we have vehicle info from previous screen or providers
      // Load initial vehicle info first (highest priority)
      if (widget.initialVehicle != null ||
          widget.initialDtcCodes != null ||
          widget.initialSymptoms != null) {
        // Use vehicle info passed from previous screen
        _loadInitialVehicleInfo();
      } else if (widget.sessionId == null) {
        // Fallback to loading from providers (VIN/DTC entry screens) only for new sessions without initial data
        _loadVehicleInfoFromProviders();
      }

      if (widget.sessionId != null) {
        // Resuming existing session: load it
        await _loadPreviousSession(widget.sessionId!);
        if (mounted) {
          setState(() {
            _isLoadingSession = false;
          });
        }
      }
      // Note: New sessions will be added via saveSession() which updates state automatically
    });

    // Industry standard: Start batch save timer for efficient message persistence
    _startBatchSaveTimer();

    // Listen to input changes to show/hide send button
    _inputController.addListener(() {
      final hasText = _inputController.text.trim().isNotEmpty;
      if (hasText != _hasText) {
        setState(() {
          _hasText = hasText;
        });
      }
    });

    // Listen to keyboard appearance to scroll up only if at bottom
    _inputFocusNode.addListener(() {
      if (_inputFocusNode.hasFocus && _messages.isNotEmpty) {
        // Wait for keyboard to appear, then scroll up if we're at bottom
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && _scrollController.hasClients) {
            // Only scroll if user is at the bottom (within 50px)
            final isAtBottom =
                _scrollController.position.pixels >=
                _scrollController.position.maxScrollExtent - 50;
            if (isAtBottom) {
              final targetPosition =
                  _scrollController.position.maxScrollExtent - 200;
              if (targetPosition > 0) {
                _scrollController.animateTo(
                  targetPosition,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            }
          }

          // Also scroll the input area to show the input field
          if (mounted && _inputScrollController.hasClients) {
            _inputScrollController.animateTo(
              _inputScrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    });

    // Listen for scroll to top to load more messages (pagination)
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        !_isLoadingMoreMessages &&
        _hasMoreMessages) {
      // With reverse ListView, load more when scrolling up (toward maxScrollExtent)
      // Trigger when within 300px of the end (older messages) - gives more buffer
      final position = _scrollController.position;
      if (position.pixels >= position.maxScrollExtent - 300 &&
          position.maxScrollExtent > 0) {
        _loadMoreMessages();
      }
    }
  }

  Future<void> _loadMoreMessages() async {
    if (_isLoadingMoreMessages || !_hasMoreMessages || _sessionId == null)
      return;
    if (!SupabaseService.isAvailable) return;

    setState(() {
      _isLoadingMoreMessages = true;
    });

    try {
      // Get the oldest message timestamp
      if (_messages.isEmpty) {
        setState(() {
          _isLoadingMoreMessages = false;
          _hasMoreMessages = false;
        });
        return;
      }

      final oldestMessage = _messages.first;
      final beforeTimestamp = oldestMessage.timestamp;

      // Load older messages
      final olderMessagesData = await _supabaseService.getChatMessages(
        _sessionId!,
        limit: _messagesPerPage,
        before: beforeTimestamp,
      );

      if (olderMessagesData.isEmpty) {
        // No more messages to load
        setState(() {
          _isLoadingMoreMessages = false;
          _hasMoreMessages = false;
        });
        return;
      }

      // Add older messages to the beginning of the array
      final olderMessages = olderMessagesData
          .map(
            (msgData) => ChatMessage(
              text: msgData['content'] as String,
              isUser: msgData['is_user'] as bool,
              timestamp: DateTime.parse(msgData['timestamp'] as String),
              imageUrls: msgData['image_urls'] != null
                  ? List<String>.from(msgData['image_urls'] as List)
                  : null,
              imageAnalysis: msgData['image_analysis'] as String?,
            ),
          )
          .toList();

      setState(() {
        _messages.insertAll(0, olderMessages);
        _isLoadingMoreMessages = false;
        _hasMoreMessages = olderMessagesData.length >= _messagesPerPage;
      });

      // With reverse ListView, scroll position naturally maintains
      // No manual position restoration needed - Flutter handles it automatically
    } catch (e) {
      setState(() {
        _isLoadingMoreMessages = false;
      });
    }
  }

  /// Load vehicle information from initial parameters passed from previous screen
  void _loadInitialVehicleInfo() {
    try {
      if (widget.initialVehicle != null) {
        setState(() {
          final vehicle = widget.initialVehicle!;
          _capturedVIN = vehicle.vin;
          _decodedVehicle = vehicle;
          _manualVin = vehicle.vin;
          _manualYear = vehicle.year?.toString();
          _manualMake = vehicle.make;
          _manualModel = vehicle.model;
          _manualEngine = vehicle.engine;
          _manualMileage = vehicle.mileage?.toString();
        });
      }

      if (widget.initialDtcCodes != null &&
          widget.initialDtcCodes!.isNotEmpty) {
        setState(() {
          _manualDtcCodes = widget.initialDtcCodes!.join(', ');
        });
      }

      if (widget.initialSymptoms != null &&
          widget.initialSymptoms!.isNotEmpty) {
        setState(() {
          _manualSymptoms = widget.initialSymptoms;
        });
      }

      // Save the vehicle info to Supabase
      if (widget.initialVehicle != null ||
          widget.initialDtcCodes != null ||
          widget.initialSymptoms != null) {
        _saveVehicleInfo(
          widget.initialVehicle?.vin ?? '',
          widget.initialVehicle?.year?.toString() ?? '',
          widget.initialVehicle?.make ?? '',
          widget.initialVehicle?.model ?? '',
          widget.initialVehicle?.engine ?? '',
          widget.initialVehicle?.mileage?.toString() ?? '',
          widget.initialDtcCodes?.join(', ') ?? '',
          widget.initialSymptoms ?? '',
        );
      }
    } catch (e) {
      // Silently fail - vehicle info is optional
    }
  }

  /// Load vehicle information and DTC codes from Riverpod providers (VIN/DTC entry screens)
  void _loadVehicleInfoFromProviders() {
    try {
      // Read vehicle info from VIN provider
      final vinState = ref.read(vinStateProvider);
      final dtcState = ref.read(dtcStateProvider);

      // Extract vehicle info
      final vehicle = vinState.currentVehicle;
      final dtcCodes = dtcState.dtcInput;
      final symptoms = dtcState.symptoms;

      // Only populate if we have any data
      if (vehicle != null || dtcCodes.isNotEmpty || symptoms.isNotEmpty) {
        setState(() {
          // Set vehicle information
          if (vehicle != null) {
            _capturedVIN = vehicle.vin;
            _decodedVehicle = vehicle;
            _manualVin = vehicle.vin;
            _manualYear = vehicle.year?.toString();
            _manualMake = vehicle.make;
            _manualModel = vehicle.model;
            _manualEngine = vehicle.engine;
            _manualMileage = vehicle.mileage?.toString();
          }

          // Set DTC codes and symptoms
          if (dtcCodes.isNotEmpty) {
            _manualDtcCodes = dtcCodes;
          }
          if (symptoms.isNotEmpty) {
            _manualSymptoms = symptoms;
          }
        });

        // Save the vehicle info to Supabase
        _saveVehicleInfo(
          vehicle?.vin ?? '',
          vehicle?.year?.toString() ?? '',
          vehicle?.make ?? '',
          vehicle?.model ?? '',
          vehicle?.engine ?? '',
          vehicle?.mileage?.toString() ?? '',
          dtcCodes,
          symptoms,
        );

        // Clear the providers now that we've loaded the data
        ref.read(vinStateProvider.notifier).reset();
        ref.read(dtcStateProvider.notifier).clearAll();
      }
    } catch (e) {
      // Silently fail if providers can't be accessed
      // This might happen if navigating directly to chat without going through VIN/DTC screens
    }
  }

  Future<void> _loadPreviousSession(String sessionId) async {
    if (!SupabaseService.isAvailable) return;

    try {
      // Load all messages from JSONB array (efficient with batch storage)
      final results = await Future.wait([
        _supabaseService.downloadSession(sessionId),
        _supabaseService.getChatMessages(
          sessionId,
          loadAll: true,
        ), // Load all messages from JSONB
        _supabaseService.getStepRatings(sessionId),
      ]);

      // Extract results
      final session = results[0] as DiagnosticSession?;
      if (session == null) return;

      final chatMessagesData = results[1] as List<Map<String, dynamic>>;
      final stepRatingsData = results[2] as List<Map<String, dynamic>>;

      setState(() {
        // Set session info
        _sessionId = sessionId;
        _sessionStartTime = session.createdAt;
        _sessionUploadedToSupabase = true; // Session already exists in Supabase
        _isSessionCompleted =
            session.status == SessionStatus.completed; // Track if completed

        // Set session title (no animation for existing sessions)
        _sessionTitle = session.title ?? 'Mychanic';
        _shouldAnimateTitle =
            false; // Don't animate when loading existing session

        // Set vehicle info (check for VIN OR parsed vehicle data)
        // Industry standard: Persist vehicle even without VIN (user may have entered make/model/year)
        if (session.vehicle.vin != null ||
            (session.vehicle.make != null &&
                session.vehicle.make != 'Unknown')) {
          _capturedVIN = session.vehicle.vin;
          _decodedVehicle = session.vehicle;
          _manualVin = session.vehicle.vin;
          _manualYear = session.vehicle.year?.toString();
          _manualMake = session.vehicle.make;
          _manualModel = session.vehicle.model;
          _manualEngine = session.vehicle.engine;
          _manualMileage = session.vehicle.mileage?.toString();
        }

        // Load manually entered DTC codes and symptoms for persistence
        if (session.dtcCodes != null && session.dtcCodes!.isNotEmpty) {
          _manualDtcCodes = session.dtcCodes!.join(', ');
        }
        if (session.symptoms != null && session.symptoms!.isNotEmpty) {
          _manualSymptoms = session.symptoms;
        }

        // Load chat messages (including images and RAG data)
        _messages.clear();
        for (var msgData in chatMessagesData) {
          _messages.add(
            ChatMessage(
              text:
                  msgData['content']
                      as String, // Fixed: use 'content' not 'message_text'
              isUser:
                  msgData['is_user']
                      as bool, // Fixed: use 'is_user' not 'is_user_message'
              timestamp: DateTime.parse(
                msgData['timestamp'] as String,
              ), // Fixed: use 'timestamp' not 'created_at'
              imageUrls: msgData['image_urls'] != null
                  ? List<String>.from(msgData['image_urls'] as List)
                  : null,
              imageAnalysis:
                  msgData['image_analysis']
                      as String?, // RAG: Load cached image descriptions
            ),
          );
        }

        // Load step ratings
        _stepRatings.clear();
        final stepsWithRatings =
            <String>{}; // Track which steps have been worked on

        for (var ratingData in stepRatingsData) {
          final stepText = ratingData['step_text'];
          final rating =
              ratingData['rating']
                  as String?; // 'helpful', 'not_applicable', 'not_helpful', or null
          final isWorking = ratingData['is_working'] as bool?;

          if (stepText != null) {
            _stepRatings[stepText] = rating;
            // If this step was ever worked on, track it
            if (isWorking == true || rating != null) {
              stepsWithRatings.add(stepText);
            }
          }
        }

        // Load active steps from the session
        // CRITICAL: Steps are stored clean in DB, but we need to restore them WITH markdown
        // to match the format used in _buildStepItem comparisons
        _activeSteps.clear();

        // Get all step descriptions from the saved session
        final savedStepDescriptions = session.steps
            .map((step) => step.description)
            .toSet();

        // Scan through all messages to find steps with markdown formatting that match saved steps
        for (final message in _messages) {
          if (!message.isUser) {
            // Parse AI message for step items (look for numbered items)
            final lines = message.text.split('\n');
            for (final line in lines) {
              final trimmed = line.trim();
              // Check if this line looks like a numbered step
              if (RegExp(r'^\d+\.?\s+').hasMatch(trimmed)) {
                final cleanLine = trimmed.replaceAll(RegExp(r'\*\*'), '');
                // If this matches a saved step, add it WITH formatting
                if (savedStepDescriptions.contains(cleanLine)) {
                  if (!_activeSteps.contains(trimmed)) {
                    _activeSteps.add(trimmed); // Add with markdown formatting
                  }
                }
              }
            }
          }
        }

        // Industry standard: ONLY load active steps from session.steps (the source of truth)
        // Do NOT add rated steps back to the dropdown - ratings are just metadata
        // If user removed a step from dropdown, it should stay removed even if rated

        // All messages loaded from JSONB array - no pagination needed
        _hasMoreMessages =
            false; // All messages loaded at once with batch storage
        _isLoadingMoreMessages = false;
      });

      // No scroll positioning needed - reverse ListView naturally starts at "bottom"
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.errorLoadingSession(e.toString())),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    // Industry standard: Save any unsaved messages before disposing
    _batchSaveTimer?.cancel();
    if (_hasUnsavedMessages) {
      _batchSaveMessages(); // Final save before exit
    }

    _inputController.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    _inputScrollController.dispose();
    super.dispose();
  }

  // IMAGE ATTACHMENT METHODS

  /// Show bottom sheet to select image from camera or gallery
  Future<void> _showImagePickerOptions() async {
    if (_selectedImages.length >= 10) {
      final l10n = AppLocalizations.of(context)!;
      Fluttertoast.showToast(
        msg: l10n.maximumImagesPerMessage,
        backgroundColor: Colors.orange,
      );
      return;
    }

    // Industry standard: Dismiss keyboard before showing modal to prevent bounce
    _inputFocusNode.unfocus();

    // Small delay to let keyboard dismiss smoothly before modal appears
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;

    if (Platform.isIOS) {
      // iOS-style action sheet
      showCupertinoModalPopup(
        context: context,
        builder: (context) => CupertinoActionSheet(
          title: Text(l10n.attachImage),
          actions: [
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
              child: Text(l10n.takePhoto),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
              child: Text(l10n.chooseFromGallery),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ),
      );
    } else {
      // Android-style bottom sheet
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(l10n.takePhoto),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(l10n.chooseFromGallery),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  /// Pick image from camera or gallery
  /// Industry standard: Gallery = multi-select, Camera = single
  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        // Gallery: Multi-select (WhatsApp/Telegram style)
        final List<XFile> images = await _imagePicker.pickMultiImage(
          imageQuality: 85, // Compress to 85% quality
        );

        if (images.isNotEmpty) {
          // Check if adding these would exceed limit
          final totalAfterAdd = _selectedImages.length + images.length;
          if (totalAfterAdd > 10) {
            final l10n = AppLocalizations.of(context)!;
            final canAdd = 10 - _selectedImages.length;
            Fluttertoast.showToast(
              msg: l10n.canAddMoreImages(canAdd),
              backgroundColor: Colors.orange,
            );

            // Add only what fits
            if (canAdd > 0) {
              setState(() {
                _selectedImages.addAll(
                  images.take(canAdd).map((xfile) => File(xfile.path)),
                );
              });
            }
          } else {
            setState(() {
              _selectedImages.addAll(images.map((xfile) => File(xfile.path)));
            });
          }
        }
      } else {
        // Camera: Single capture
        final XFile? image = await _imagePicker.pickImage(
          source: source,
          imageQuality: 85, // Compress to 85% quality
        );

        if (image != null) {
          // Check limit
          if (_selectedImages.length >= 10) {
            final l10n = AppLocalizations.of(context)!;
            Fluttertoast.showToast(
              msg: l10n.maximumImagesPerMessage,
              backgroundColor: Colors.orange,
            );
            return;
          }

          setState(() {
            _selectedImages.add(File(image.path));
          });
        }
      }
    } catch (e) {
      final l10n = AppLocalizations.of(context)!;
      Fluttertoast.showToast(
        msg: l10n.failedToPickImage,
        backgroundColor: Colors.red,
      );
    }
  }

  /// Remove selected image
  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  /// Industry standard: Start timer for batch saving messages
  void _startBatchSaveTimer() {
    _batchSaveTimer?.cancel();
    _batchSaveTimer = Timer.periodic(_batchSaveInterval, (timer) {
      if (_hasUnsavedMessages && mounted) {
        _batchSaveMessages();
      }
    });
  }

  /// Industry standard: Batch save all messages to Supabase
  /// Stores messages as JSON array in diagnostic_sessions table (single document pattern)
  Future<void> _batchSaveMessages() async {
    if (_sessionId == null || _messages.isEmpty) return;
    if (!SupabaseService.isAvailable) return;

    try {
      // Convert messages to JSON format (including images and RAG data)
      final messagesJson = _messages
          .map(
            (msg) => {
              'content': msg.text,
              'is_user': msg.isUser,
              'timestamp': msg.timestamp.toUtc().toIso8601String(),
              if (msg.imageUrls != null && msg.imageUrls!.isNotEmpty)
                'image_urls': msg.imageUrls, // Store image URLs
              if (msg.imageAnalysis != null)
                'image_analysis':
                    msg.imageAnalysis, // RAG: Store AI's image description
            },
          )
          .toList();

      // Upsert session with messages array (efficient single-row update)
      final sw = Stopwatch()..start();
      await SupabaseService.client
          .from('diagnostic_sessions')
          .update({
            'messages_data': messagesJson, // Store as JSONB array
            'message_count': _messages.length,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', _sessionId!);
      sw.stop();
      LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);

      _hasUnsavedMessages = false;
    } catch (e) {
      LokiService.instance.logSupabaseError(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: 0, errorMessage: e.toString(), sessionId: _sessionId);
      // Don't throw - we'll retry on next timer tick
    }
  }

  void _showSettingsMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Title
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Settings',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minSize: 32,
                      onPressed: () => Navigator.pop(context),
                      child: const Icon(
                        Icons.close,
                        color: AppTheme.charcoal,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24, thickness: 0.5),

              // Menu items
              _IOSMenuTile(
                icon: Icons.language,
                title: 'Language',
                onTap: () {
                  Navigator.pop(context);
                  _showLanguageDialog(context);
                },
              ),
              _IOSMenuTile(
                icon: Icons.history,
                title: 'Recent Sessions',
                onTap: () {
                  Navigator.pop(context);
                  context.push(AppRouter.sessionHistory);
                },
              ),
              _IOSMenuTile(
                icon: Icons.info_outline,
                title: 'About',
                onTap: () {
                  Navigator.pop(context);
                  _showAboutDialog(context);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = ref.read(languageProvider);

    if (Platform.isIOS) {
      showCupertinoDialog(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(l10n.selectLanguage),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () {
                  ref
                      .read(languageProvider.notifier)
                      .setLanguage(const Locale('en'));
                  Navigator.pop(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        currentLocale.languageCode == 'en'
                            ? CupertinoIcons.check_mark_circled_solid
                            : CupertinoIcons.circle,
                        color: currentLocale.languageCode == 'en'
                            ? CupertinoColors.activeBlue
                            : CupertinoColors.systemGrey,
                      ),
                      const SizedBox(width: 12),
                      Text(l10n.english),
                    ],
                  ),
                ),
              ),
              const Divider(),
              GestureDetector(
                onTap: () {
                  ref
                      .read(languageProvider.notifier)
                      .setLanguage(const Locale('es'));
                  Navigator.pop(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        currentLocale.languageCode == 'es'
                            ? CupertinoIcons.check_mark_circled_solid
                            : CupertinoIcons.circle,
                        color: currentLocale.languageCode == 'es'
                            ? CupertinoColors.activeBlue
                            : CupertinoColors.systemGrey,
                      ),
                      const SizedBox(width: 12),
                      Text(l10n.spanish),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.selectLanguage),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text(l10n.english),
                value: 'en',
                groupValue: currentLocale.languageCode,
                onChanged: (value) {
                  if (value != null) {
                    ref
                        .read(languageProvider.notifier)
                        .setLanguage(Locale(value));
                    Navigator.pop(context);
                  }
                },
              ),
              RadioListTile<String>(
                title: Text(l10n.spanish),
                value: 'es',
                groupValue: currentLocale.languageCode,
                onChanged: (value) {
                  if (value != null) {
                    ref
                        .read(languageProvider.notifier)
                        .setLanguage(Locale(value));
                    Navigator.pop(context);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );
    }
  }

  // Industry standard: Native platform dialog for About screen
  void _showAboutDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (Platform.isIOS) {
      showCupertinoDialog(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(l10n.aboutMychanic),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 12),
              Text(l10n.version),
              const SizedBox(height: 8),
              Text(l10n.aiPoweredDiagnostic),
              const SizedBox(height: 16),
              Text(
                l10n.copyright,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.mediumGray,
                ),
              ),
            ],
          ),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.close),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.aboutMychanic),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.version),
              const SizedBox(height: 8),
              Text(l10n.aiPoweredDiagnostic),
              const SizedBox(height: 16),
              Text(
                l10n.copyright,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.mediumGray,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.close),
            ),
          ],
        ),
      );
    }
  }

  void _showVehicleInfoDialog() {
    // Auto-populate all fields from decoded vehicle data AND stored manual entries
    final vinController = TextEditingController(
      text: _manualVin ?? _decodedVehicle?.vin ?? _capturedVIN ?? '',
    );
    final yearController = TextEditingController(
      text: _manualYear ?? _decodedVehicle?.year?.toString() ?? '',
    );
    final makeController = TextEditingController(
      text: _manualMake ?? _decodedVehicle?.make ?? '',
    );
    final modelController = TextEditingController(
      text: _manualModel ?? _decodedVehicle?.model ?? '',
    );
    final engineController = TextEditingController(
      text: _manualEngine ?? _decodedVehicle?.engine ?? '',
    );
    final mileageController = TextEditingController(
      text: _manualMileage ?? _decodedVehicle?.mileage?.toString() ?? '',
    );
    final dtcCodesController = TextEditingController(
      text: _manualDtcCodes ?? '',
    );
    final symptomsController = TextEditingController(
      text: _manualSymptoms ?? '',
    );

    if (Platform.isIOS) {
      _showIOSVehicleInfoDialog(
        vinController,
        yearController,
        makeController,
        modelController,
        engineController,
        mileageController,
        dtcCodesController,
        symptomsController,
      );
    } else {
      _showAndroidVehicleInfoDialog(
        vinController,
        yearController,
        makeController,
        modelController,
        engineController,
        mileageController,
        dtcCodesController,
        symptomsController,
      );
    }
  }

  void _showIOSVehicleInfoDialog(
    TextEditingController vinController,
    TextEditingController yearController,
    TextEditingController makeController,
    TextEditingController modelController,
    TextEditingController engineController,
    TextEditingController mileageController,
    TextEditingController dtcCodesController,
    TextEditingController symptomsController,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: false,
      constraints: const BoxConstraints.expand(),
      builder: (context) => SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.only(top: 24),
          child: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Colors.grey.shade300),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(width: 44), // Smaller spacer
                        Expanded(
                          child: Text(
                            l10n.vehicleAndDiagnosticInfo,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minSize: 44,
                          onPressed: () {
                            // Close the dialog - data is already auto-saved
                            Navigator.pop(context);
                          },
                          child: Text(l10n.done),
                        ),
                      ],
                    ),
                  ),
                  // Content
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.manual,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        20,
                        20,
                        MediaQuery.of(context).viewInsets.bottom + 20,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.vehicleInformationTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: AppTheme.charcoal,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: CupertinoTextField(
                                  controller: vinController,
                                  placeholder: l10n.vinOptional,
                                  padding: const EdgeInsets.all(14),
                                  onChanged: (_) => _saveVehicleInfo(
                                    vinController.text,
                                    yearController.text,
                                    makeController.text,
                                    modelController.text,
                                    engineController.text,
                                    mileageController.text,
                                    dtcCodesController.text,
                                    symptomsController.text,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                onPressed: () => _handleRescanVinFromDialog(
                                  context,
                                  vinController,
                                  yearController,
                                  makeController,
                                  modelController,
                                  engineController,
                                  mileageController,
                                  dtcCodesController,
                                  symptomsController,
                                ),
                                child: Icon(
                                  Icons.camera_alt,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: yearController,
                            placeholder: l10n.yearPlaceholder,
                            keyboardType: TextInputType.number,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: makeController,
                            placeholder: l10n.makePlaceholder,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: modelController,
                            placeholder: l10n.modelPlaceholder,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: engineController,
                            placeholder: l10n.enginePlaceholder,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: mileageController,
                            placeholder: l10n.mileagePlaceholder,
                            keyboardType: TextInputType.number,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            l10n.diagnosticInformationTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: AppTheme.charcoal,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: dtcCodesController,
                            placeholder: l10n.dtcCodesPlaceholder,
                            padding: const EdgeInsets.all(14),
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: symptomsController,
                            placeholder: l10n.symptomsPlaceholder,
                            padding: const EdgeInsets.all(14),
                            maxLines: 3,
                            onChanged: (_) => _saveVehicleInfo(
                              vinController.text,
                              yearController.text,
                              makeController.text,
                              modelController.text,
                              engineController.text,
                              mileageController.text,
                              dtcCodesController.text,
                              symptomsController.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showAndroidVehicleInfoDialog(
    TextEditingController vinController,
    TextEditingController yearController,
    TextEditingController makeController,
    TextEditingController modelController,
    TextEditingController engineController,
    TextEditingController mileageController,
    TextEditingController dtcCodesController,
    TextEditingController symptomsController,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: false,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 44), // Smaller spacer
                      Expanded(
                        child: Text(
                          l10n.vehicleAndDiagnosticInfo,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          // Close the dialog - data is already auto-saved
                          Navigator.pop(context);
                        },
                        child: Text(
                          l10n.done,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Content
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.manual,
                    padding: EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      MediaQuery.of(context).viewInsets.bottom + 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.vehicleInformationTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppTheme.charcoal,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: vinController,
                                decoration: InputDecoration(
                                  labelText: l10n.vinLabel,
                                  hintText: l10n.vinHintOptional,
                                  border: const OutlineInputBorder(),
                                ),
                                onChanged: (_) => _saveVehicleInfo(
                                  vinController.text,
                                  yearController.text,
                                  makeController.text,
                                  modelController.text,
                                  engineController.text,
                                  mileageController.text,
                                  dtcCodesController.text,
                                  symptomsController.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: IconButton(
                                icon: Icon(
                                  Icons.camera_alt,
                                  color: AppTheme.primaryColor,
                                ),
                                onPressed: () => _handleRescanVinFromDialog(
                                  context,
                                  vinController,
                                  yearController,
                                  makeController,
                                  modelController,
                                  engineController,
                                  mileageController,
                                  dtcCodesController,
                                  symptomsController,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: yearController,
                          decoration: InputDecoration(
                            labelText: l10n.yearLabel,
                            hintText: l10n.yearHint,
                            border: const OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: makeController,
                          decoration: InputDecoration(
                            labelText: l10n.makeLabel,
                            hintText: l10n.makeHint,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: modelController,
                          decoration: InputDecoration(
                            labelText: l10n.modelLabel,
                            hintText: l10n.modelHint,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: engineController,
                          decoration: InputDecoration(
                            labelText: l10n.engineLabel,
                            hintText: l10n.engineHint,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: mileageController,
                          decoration: InputDecoration(
                            labelText: l10n.mileageLabel,
                            hintText: l10n.mileageHint,
                            border: const OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l10n.diagnosticInformationTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppTheme.charcoal,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: dtcCodesController,
                          decoration: InputDecoration(
                            labelText: l10n.dtcCodesLabel,
                            hintText: l10n.dtcCodesHint,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: symptomsController,
                          decoration: InputDecoration(
                            labelText: l10n.symptomsLabel,
                            hintText: l10n.symptomsHint,
                            border: const OutlineInputBorder(),
                          ),
                          maxLines: 3,
                          onChanged: (_) => _saveVehicleInfo(
                            vinController.text,
                            yearController.text,
                            makeController.text,
                            modelController.text,
                            engineController.text,
                            mileageController.text,
                            dtcCodesController.text,
                            symptomsController.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveVehicleInfo(
    String vin,
    String year,
    String make,
    String model,
    String engine,
    String mileage,
    String dtcCodes,
    String symptoms,
  ) async {
    final updatedVehicle = Vehicle(
      vin: vin.isNotEmpty ? vin : null,
      year: year.isNotEmpty ? int.tryParse(year) : null,
      make: make.isNotEmpty ? make : null,
      model: model.isNotEmpty ? model : null,
      engine: engine.isNotEmpty ? engine : null,
      mileage: mileage.isNotEmpty ? int.tryParse(mileage) : null,
    );

    final hasVehicleInfo =
        updatedVehicle.vin != null ||
        updatedVehicle.year != null ||
        updatedVehicle.make != null ||
        updatedVehicle.model != null ||
        updatedVehicle.engine != null ||
        updatedVehicle.mileage != null;

    setState(() {
      _manualVin = vin.isNotEmpty ? vin : null;
      _capturedVIN = vin.isNotEmpty ? vin : null;
      _manualYear = year.isNotEmpty ? year : null;
      _manualMake = make.isNotEmpty ? make : null;
      _manualModel = model.isNotEmpty ? model : null;
      _manualEngine = engine.isNotEmpty ? engine : null;
      _manualMileage = mileage.isNotEmpty ? mileage : null;
      _decodedVehicle = hasVehicleInfo ? updatedVehicle : null;
      _manualDtcCodes = dtcCodes.isNotEmpty ? dtcCodes : null;
      _manualSymptoms = symptoms.isNotEmpty ? symptoms : null;
    });

    // Parse DTC codes (comma-separated)
    List<String> dtcList = [];
    if (dtcCodes.isNotEmpty) {
      dtcList = dtcCodes
          .split(',')
          .map((code) => code.trim().toUpperCase())
          .where((code) => code.isNotEmpty)
          .toList();
    }

    // Store all vehicle and diagnostic info to the session
    // Create or update session in Supabase
    if (SupabaseService.isAvailable) {
      try {
        // Initialize session if not exists
        if (_sessionId == null) {
          _sessionId = const Uuid().v4();
          _sessionStartTime = DateTime.now();
        }

        final currentUser = ref.read(currentUserProvider);

        final sw = Stopwatch()..start();
        await SupabaseService.client.from('diagnostic_sessions').upsert({
          'id': _sessionId,
          'user_id': currentUser?.id,
          'shop_id': currentUser?.shopId,
          'vin': vin.isNotEmpty ? vin : null,
          'vehicle_year': year.isNotEmpty ? int.tryParse(year) : null,
          'vehicle_make': make.isNotEmpty ? make : null,
          'vehicle_model': model.isNotEmpty ? model : null,
          'vehicle_engine': engine.isNotEmpty ? engine : null,
          'vehicle_mileage': mileage.isNotEmpty ? int.tryParse(mileage) : null,
          'dtc_codes': dtcList.isNotEmpty ? dtcList : null,
          'symptoms': symptoms.isNotEmpty ? symptoms : null,
          'status': 'in_progress',
          'session_started_at': _sessionStartTime?.toUtc().toIso8601String(),
          'created_at': _sessionStartTime?.toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        sw.stop();
        LokiService.instance.logSupabaseSuccess(operation: 'upsert', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      } catch (e) {
        LokiService.instance.logSupabaseError(operation: 'upsert', table: 'diagnostic_sessions', responseTimeMs: 0, errorMessage: e.toString(), sessionId: _sessionId);
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.errorSavingInformation(e.toString())),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildLoadingIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.mychanicBlue),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Generating...',
            style: TextStyle(
              color: AppTheme.mediumGray,
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage message) {
    if (message.isUser) {
      // User message - rounded bubble like the input field
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16, left: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Show images if present
              if (message.hasImages && message.imageUrls != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: message.imageUrls!.map((url) {
                      return GestureDetector(
                        onTap: () =>
                            _showFullScreenImage(url, message.imageUrls!),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            url,
                            width: 120,
                            height: 120,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                width: 120,
                                height: 120,
                                color: AppTheme.lightGray,
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 120,
                                height: 120,
                                color: AppTheme.lightGray,
                                child: const Icon(
                                  Icons.error,
                                  color: AppTheme.mediumGray,
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              // Text message bubble
              if (message.text.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.mychanicBlue,
                    borderRadius: BorderRadius.circular(
                      24,
                    ), // Match input field rounding
                  ),
                  child: SelectableText(
                    message.text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    } else {
      // AI message - flat against gray background (ChatGPT style)
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16, right: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: message.text.isEmpty
              ? _buildLoadingIndicator()
              : _buildFormattedText(message.text),
        ),
      );
    }
  }

  /// Show full-screen image viewer
  void _showFullScreenImage(String initialUrl, List<String> allUrls) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) =>
            _FullScreenImageViewer(initialUrl: initialUrl, imageUrls: allUrls),
      ),
    );
  }

  Widget _buildFormattedText(String text) {
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }

      // Check for numbered steps (1., 2., etc.) and substeps (1.1, 1.2, etc.)
      // Also handle cases where header and step are on same line (e.g., "Header:1. Step:")
      // Now more flexible to catch substeps even without space (e.g., "3.2Determine")
      // Match: number + optional(.number) + optional(.) + (space OR uppercase letter OR **)
      if (RegExp(r'^\d+(?:\.\d+)?\.?(?:\s+|[A-Z]|\*\*)').hasMatch(line) ||
          RegExp(r':\d+(?:\.\d+)?\.?(?:\s+|[A-Z]|\*\*)').hasMatch(line)) {
        // Extract just the step part if it starts with a header
        String stepText = line;
        if (line.contains(RegExp(r':\d+(?:\.\d+)?\.?(?:\s+|[A-Z]|\*\*)'))) {
          // Split at the number and take everything from the number onwards
          final match = RegExp(
            r'(\d+(?:\.\d+)?\.?(?:\s+|[A-Z]|\*\*).*)',
          ).firstMatch(line);
          if (match != null) {
            stepText = match.group(1)!;
          }
        }
        widgets.add(_buildStepItem(stepText));
      }
      // Check for bold headers (**text:**) but not numbered steps
      else if (line.startsWith('**') &&
          line.contains(':**') &&
          !RegExp(r'\d+').hasMatch(line)) {
        widgets.add(_buildBoldHeader(line));
      }
      // Check for bullet points
      else if (line.startsWith('- ')) {
        widgets.add(_buildBulletPoint(line.substring(2)));
      }
      // Regular text
      else {
        widgets.add(_buildRichText(line));
      }

      if (i < lines.length - 1) {
        widgets.add(const SizedBox(height: 8));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget _buildStepItem(String text) {
    final isActive = _activeSteps.contains(text);
    // Normalize step text (remove ** markdown) for consistent key matching with DB
    final normalizedText = text.replaceAll(RegExp(r'\*\*'), '');
    final rating = _stepRatings[normalizedText];
    // Check if this is a substep (e.g., "3.1")
    final isSubstep = RegExp(r'^\d+\.\d+\s').hasMatch(normalizedText);

    return GestureDetector(
      onTap: () async {
        setState(() {
          // Toggle: if already active, remove. Otherwise, add to list.
          if (isActive) {
            _activeSteps.remove(text);
          } else {
            _activeSteps.add(text);
          }
        });

        if (!isActive) {
          // Mark as working on this step in database
          await _markStepAsWorking(text);
        } else {
          // Step was unselected - update session to remove it
          await _createOrUpdateSession();
        }
      },
      child: Container(
        margin: EdgeInsets.only(
          bottom: 12,
          left: isSubstep ? 24 : 0, // Indent substeps
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isActive
              ? AppTheme.mychanicBlue.withOpacity(0.1)
              : AppTheme.pureWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? AppTheme.mychanicBlue : AppTheme.lightGray,
            width: isActive ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Always show radio button indicator - checked when active, unchecked when not
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(
                isActive
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isActive ? AppTheme.mychanicBlue : AppTheme.mediumGray,
                size: isSubstep ? 20 : 24, // Smaller icon for substeps
              ),
            ),
            Expanded(child: _buildRichText(text)),
            // Always show rating buttons for all steps
            const SizedBox(width: 8),
            // Helpful button (green checkmark)
            GestureDetector(
              onTap: () async {
                final newRating = rating == 'helpful' ? null : 'helpful';

                setState(() {
                  _stepRatings[normalizedText] = newRating;
                });

                await _saveStepRating(text, newRating);

                // Show feedback toast only when rating is selected (not when cleared)
                if (newRating != null) {
                  final l10n = AppLocalizations.of(context)!;
                  Fluttertoast.cancel(); // Cancel any previous toast
                  Fluttertoast.showToast(
                    msg: l10n.markedAsHelpful,
                    toastLength: Toast.LENGTH_SHORT,
                    gravity: ToastGravity.BOTTOM,
                    timeInSecForIosWeb: 2,
                    backgroundColor: Colors.green[600],
                    textColor: Colors.white,
                    fontSize: 14.0,
                  );
                }
              },
              child: Icon(
                Icons.check_circle,
                size: 22,
                color: rating == 'helpful'
                    ? Colors.green[600]
                    : AppTheme.mediumGray.withOpacity(0.4),
              ),
            ),
            const SizedBox(width: 8),
            // Not helpful button (red X)
            GestureDetector(
              onTap: () async {
                final newRating = rating == 'not_helpful'
                    ? null
                    : 'not_helpful';
                setState(() {
                  _stepRatings[normalizedText] = newRating;
                });
                await _saveStepRating(text, newRating);

                // Show feedback toast only when rating is selected (not when cleared)
                if (newRating != null) {
                  final l10n = AppLocalizations.of(context)!;
                  Fluttertoast.cancel(); // Cancel any previous toast
                  Fluttertoast.showToast(
                    msg: l10n.markedAsNotHelpful,
                    toastLength: Toast.LENGTH_SHORT,
                    gravity: ToastGravity.BOTTOM,
                    timeInSecForIosWeb: 2,
                    backgroundColor: Colors.red[600],
                    textColor: Colors.white,
                    fontSize: 14.0,
                  );
                }
              },
              child: Icon(
                Icons.close_rounded,
                size: 22,
                color: rating == 'not_helpful'
                    ? Colors.red[600]
                    : AppTheme.mediumGray.withOpacity(0.4),
              ),
            ),
            const SizedBox(width: 12),
            // N/A button
            GestureDetector(
              onTap: () async {
                final newRating = rating == 'not_applicable'
                    ? null
                    : 'not_applicable';
                setState(() {
                  _stepRatings[normalizedText] = newRating;
                });
                await _saveStepRating(text, newRating);

                // Show feedback toast only when rating is selected (not when cleared)
                if (newRating != null) {
                  final l10n = AppLocalizations.of(context)!;
                  Fluttertoast.cancel(); // Cancel any previous toast
                  Fluttertoast.showToast(
                    msg: l10n.markedAsNA,
                    toastLength: Toast.LENGTH_SHORT,
                    gravity: ToastGravity.BOTTOM,
                    timeInSecForIosWeb: 2,
                    backgroundColor: Colors.orange[600],
                    textColor: Colors.white,
                    fontSize: 14.0,
                  );
                }
              },
              child: Text(
                'N/A',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: rating == 'not_applicable'
                      ? Colors.orange[600]
                      : AppTheme.mediumGray.withOpacity(0.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoldHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4, top: 8),
      child: Text(
        text.replaceAll('**', ''),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppTheme.charcoal,
        ),
      ),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(fontSize: 16, color: AppTheme.mediumGray),
          ),
          Expanded(child: _buildRichText(text)),
        ],
      ),
    );
  }

  Widget _buildRichText(String text) {
    // Clean up trailing ** or :** that shouldn't be there
    String cleanText = text
        .replaceAll(RegExp(r':\*\*$'), ':')
        .replaceAll(RegExp(r'\*\*$'), '');

    final spans = <TextSpan>[];
    // Match both **text** (with closing) and **text (without closing, extends to end or special char)
    final boldPattern = RegExp(r'\*\*([^*\n]+?)(\*\*|(?=:)|(?=\n)|$)');
    int lastEnd = 0;

    for (final match in boldPattern.allMatches(cleanText)) {
      // Add text before bold
      if (match.start > lastEnd) {
        spans.add(
          TextSpan(
            text: cleanText.substring(lastEnd, match.start),
            style: const TextStyle(
              color: AppTheme.charcoal,
              fontSize: 15,
              height: 1.5,
            ),
          ),
        );
      }

      // Add bold text (group 1 contains the content between **)
      final boldText = match.group(1)!;
      spans.add(
        TextSpan(
          text: boldText,
          style: const TextStyle(
            color: AppTheme.charcoal,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.5,
          ),
        ),
      );

      // Update lastEnd to after the match (which includes closing ** if present)
      lastEnd = match.end;
    }

    // Add remaining text
    if (lastEnd < cleanText.length) {
      spans.add(
        TextSpan(
          text: cleanText.substring(lastEnd),
          style: const TextStyle(
            color: AppTheme.charcoal,
            fontSize: 15,
            height: 1.5,
          ),
        ),
      );
    }

    return Text.rich(
      TextSpan(
        children: spans.isEmpty
            ? [
                TextSpan(
                  text: cleanText,
                  style: const TextStyle(
                    color: AppTheme.charcoal,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ]
            : spans,
      ),
    );
  }

  void _handleScanCode() {
    // Industry standard: Dismiss keyboard before showing modal to prevent bounce
    _inputFocusNode.unfocus();

    // Small delay to let keyboard dismiss smoothly before modal appears
    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (context) => VinCameraPickerEnhanced(
          currentVIN: _capturedVIN,
          onVinCaptured: (code, vehicle) {
            Navigator.pop(context);
            setState(() {
              _capturedVIN = code;
              _decodedVehicle = vehicle;
            });
            // Update session with vehicle info
            _createOrUpdateSession();
          },
          onCancel: () => Navigator.pop(context),
        ),
      );
    });
  }

  /// Handle rescanning VIN from within the vehicle info dialog
  void _handleRescanVinFromDialog(
    BuildContext dialogContext,
    TextEditingController vinController,
    TextEditingController yearController,
    TextEditingController makeController,
    TextEditingController modelController,
    TextEditingController engineController,
    TextEditingController mileageController,
    TextEditingController dtcCodesController,
    TextEditingController symptomsController,
  ) {
    // Dismiss any keyboard in the dialog
    FocusScope.of(dialogContext).unfocus();

    // Small delay to let keyboard dismiss smoothly before modal appears
    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (context) => VinCameraPickerEnhanced(
          currentVIN: vinController.text,
          onVinCaptured: (code, vehicle) {
            Navigator.pop(context);
            // Update the controllers with the scanned VIN and vehicle data
            vinController.text = code;
            if (vehicle?.year != null) {
              yearController.text = vehicle!.year!.toString();
            }
            if (vehicle?.make != null && vehicle!.make != 'Unknown') {
              makeController.text = vehicle!.make!;
            }
            if (vehicle?.model != null && vehicle!.model != 'Unknown') {
              modelController.text = vehicle!.model!;
            }
            if (vehicle?.engine != null && vehicle!.engine != 'Unknown') {
              engineController.text = vehicle!.engine!;
            }
            // Save the updated vehicle info
            _saveVehicleInfo(
              vinController.text,
              yearController.text,
              makeController.text,
              modelController.text,
              engineController.text,
              mileageController.text,
              dtcCodesController.text,
              symptomsController.text,
            );
            // Update main vehicle state
            setState(() {
              _capturedVIN = code;
              _decodedVehicle = vehicle;
            });
            // Update session with vehicle info
            _createOrUpdateSession();
          },
          onCancel: () => Navigator.pop(context),
        ),
      );
    });
  }

  /// Clear vehicle information (VIN and decoded data)
  /// Industry standard: Smart deletion based on session state
  /// - If no messages exist: Delete the entire session from both Supabase and local DB
  /// - If messages exist: Just clear VIN fields but keep session
  Future<void> _clearVehicleInfo() async {
    final hasMessages = _messages.isNotEmpty;
    final sessionIdToDelete = _sessionId;

    setState(() {
      _capturedVIN = null;
      _decodedVehicle = null;
    });

    if (sessionIdToDelete != null) {
      try {
        if (!hasMessages) {
          // No messages yet - delete the entire session from both databases
          // Use session history provider to handle deletion from both Supabase and local DB
          final deleted = await ref
              .read(sessionHistoryProvider.notifier)
              .deleteSession(sessionIdToDelete);

          if (deleted) {
            // Clear session state since it's deleted
            setState(() {
              _sessionId = null;
              _sessionStartTime = null;
              _sessionUploadedToSupabase = false;
            });
          }
        } else {
          // Messages exist - just clear VIN/vehicle fields but preserve session

          // Update Supabase
          if (SupabaseService.isAvailable) {
            final currentUser = SupabaseService.client.auth.currentUser;
            if (currentUser != null) {
              // Industry standard: Filter by user_id for security
              final sw = Stopwatch()..start();
              try {
                await SupabaseService.client
                    .from('diagnostic_sessions')
                    .update({
                      'vin': null,
                      'vehicle_year': null,
                      'vehicle_make': null,
                      'vehicle_model': null,
                      'updated_at': DateTime.now().toUtc().toIso8601String(),
                    })
                    .eq('id', sessionIdToDelete)
                    .eq('user_id', currentUser.id);
                sw.stop();
                LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
              } catch (e) {
                sw.stop();
                LokiService.instance.logSupabaseError(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds, errorMessage: e.toString(), sessionId: sessionIdToDelete);
              }
            }
          }

          // Update local database - recreate session without vehicle info
          final sessionData = DiagnosticSession(
            id: sessionIdToDelete,
            title: _sessionTitle,
            vehicle: const Vehicle(
              vin: null,
              year: null,
              make: 'Unknown',
              model: 'Unknown',
            ),
            dtcCodes: const [],
            symptoms: _messages.isNotEmpty && _messages.first.isUser
                ? _messages.first.text
                : '',
            steps: [],
            status: SessionStatus.inProgress,
            syncStatus: SyncStatus.synced,
            createdAt: _sessionStartTime ?? DateTime.now(),
            updatedAt: DateTime.now(),
          );

          await ref
              .read(sessionHistoryProvider.notifier)
              .saveSession(sessionData);
        }
      } catch (e) {
        // Silently handle database errors
      }
    }

    // Show confirmation
    final l10n = AppLocalizations.of(context)!;
    Fluttertoast.showToast(
      msg: l10n.vehicleInfoRemoved,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      timeInSecForIosWeb: 1,
      backgroundColor: AppTheme.mychanicBlue,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  Future<void> _showSessionCompletionReview() async {
    // Check if there are messages to review
    if (_messages.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.noChatSessionToReview),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final TextEditingController feedbackController = TextEditingController();
    String? selectedRating;
    bool isAlreadyCompleted = false;

    // Load previous feedback if session is already completed
    if (_sessionId != null && SupabaseService.isAvailable) {
      try {
        final previousReview = await _supabaseService.getSessionReview(
          _sessionId!,
        );
        if (previousReview != null) {
          isAlreadyCompleted = true;
          selectedRating = previousReview['rating'] as String?;
          feedbackController.text =
              (previousReview['feedback'] as String?) ?? '';
        }
      } catch (e) {
        // Silently handle error - will show empty form
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return StatefulBuilder(
          builder: (context, setModalState) => Padding(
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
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

                    const Icon(
                      Icons.check_circle_outline,
                      size: 58,
                      color: AppTheme.mychanicBlue,
                    ),
                    const SizedBox(height: 16),

                    Text(
                      isAlreadyCompleted
                          ? l10n.sessionCompleted
                          : l10n.sessionComplete,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAlreadyCompleted
                          ? l10n.reviewYourFeedbackBelow
                          : l10n.howWasDiagnosticExperience,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.mediumGray,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),

                    // Summary stats
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundGray,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              Text(
                                '${_messages.length}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.mychanicBlue,
                                ),
                              ),
                              Text(
                                l10n.messages,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.mediumGray,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            width: 1,
                            height: 40,
                            color: AppTheme.lightGray,
                          ),
                          Column(
                            children: [
                              Text(
                                '${_stepRatings.keys.length}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.mychanicBlue,
                                ),
                              ),
                              Text(
                                l10n.stepsRated,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.mediumGray,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Rating buttons
                    Text(
                      l10n.overallExperience,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Column(
                      children: [
                        _buildRatingOptionButton(
                          label: l10n.extremelyHelpful,
                          value: 'extremely_helpful',
                          isSelected: selectedRating == 'extremely_helpful',
                          onTap: () {
                            setModalState(() {
                              selectedRating = 'extremely_helpful';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildRatingOptionButton(
                          label: l10n.veryHelpful,
                          value: 'very_helpful',
                          isSelected: selectedRating == 'very_helpful',
                          onTap: () {
                            setModalState(() {
                              selectedRating = 'very_helpful';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildRatingOptionButton(
                          label: l10n.somewhatHelpful,
                          value: 'somewhat_helpful',
                          isSelected: selectedRating == 'somewhat_helpful',
                          onTap: () {
                            setModalState(() {
                              selectedRating = 'somewhat_helpful';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildRatingOptionButton(
                          label: l10n.notVeryHelpful,
                          value: 'not_very_helpful',
                          isSelected: selectedRating == 'not_very_helpful',
                          onTap: () {
                            setModalState(() {
                              selectedRating = 'not_very_helpful';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildRatingOptionButton(
                          label: l10n.notHelpfulAtAll,
                          value: 'not_helpful_at_all',
                          isSelected: selectedRating == 'not_helpful_at_all',
                          onTap: () {
                            setModalState(() {
                              selectedRating = 'not_helpful_at_all';
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Optional feedback text field
                    TextField(
                      controller: feedbackController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: l10n.additionalFeedbackOptional,
                        hintStyle: const TextStyle(
                          color: AppTheme.mediumGray,
                          fontSize: 14,
                        ),
                        filled: true,
                        fillColor: AppTheme.backgroundGray,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 24),

                    // Submit button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: selectedRating != null || isAlreadyCompleted
                            ? () async {
                                Navigator.pop(context); // Close dialog first

                                // Industry standard: Navigate immediately to home screen
                                if (context.mounted) {
                                  context.go(
                                    '/home',
                                  ); // Navigate to home screen immediately
                                }

                                // If rating changed, save in background
                                if (selectedRating != null &&
                                    !isAlreadyCompleted) {
                                  final rating = selectedRating!;
                                  final feedback = feedbackController.text;
                                  _submitSessionReview(rating, feedback);
                                } else if (selectedRating != null &&
                                    isAlreadyCompleted) {
                                  // Update existing review
                                  final rating = selectedRating!;
                                  final feedback = feedbackController.text;
                                  _submitSessionReview(rating, feedback);
                                }
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.mychanicBlue,
                          disabledBackgroundColor: AppTheme.lightGray,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          isAlreadyCompleted
                              ? l10n.backToHome
                              : l10n.completeSession,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color:
                                (selectedRating != null || isAlreadyCompleted)
                                ? AppTheme.pureWhite
                                : AppTheme.mediumGray,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Cancel button
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        l10n.cancel,
                        style: TextStyle(
                          color: AppTheme.mediumGray,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRatingOptionButton({
    required String label,
    required String value,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.mychanicBlue : AppTheme.pureWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppTheme.mychanicBlue : AppTheme.lightGray,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isSelected ? AppTheme.pureWhite : AppTheme.mediumGray,
              size: 26,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                color: isSelected ? AppTheme.pureWhite : AppTheme.charcoal,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Resume a completed session (change status from completed to in-progress)
  Future<void> _resumeSession() async {
    if (_sessionId == null) return;

    setState(() {
      _isSessionCompleted = false; // Mark as in-progress in UI
    });

    try {
      // Update session status to in-progress in Supabase
      if (SupabaseService.isAvailable) {
        final currentUser = SupabaseService.client.auth.currentUser;
        if (currentUser != null) {
          final sw = Stopwatch()..start();
          await SupabaseService.client
              .from('diagnostic_sessions')
              .update({
                'status': 'in_progress',
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', _sessionId!)
              .eq('user_id', currentUser.id);
          sw.stop();
          LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
        }
      }

      // Update local database
      final session = await _supabaseService.downloadSession(_sessionId!);
      if (session != null) {
        final updatedSession = DiagnosticSession(
          id: session.id,
          title: session.title,
          vehicle: session.vehicle,
          dtcCodes: session.dtcCodes,
          symptoms: session.symptoms,
          steps: session.steps,
          status: SessionStatus.inProgress, // Change to in-progress
          syncStatus: SyncStatus.synced,
          createdAt: session.createdAt,
          updatedAt: DateTime.now(),
        );
        await ref
            .read(sessionHistoryProvider.notifier)
            .saveSession(updatedSession);
      }

      // Show confirmation toast
      Fluttertoast.showToast(
        msg: "Session resumed",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        timeInSecForIosWeb: 1,
        backgroundColor: AppTheme.mychanicBlue,
        textColor: Colors.white,
        fontSize: 16.0,
      );
    } catch (e) {
      LokiService.instance.logSupabaseError(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: 0, errorMessage: e.toString(), sessionId: _sessionId);
      // Silently handle error
    }
  }

  /// Helper: Extract symptom/issue from user text using OpenAI
  /// Industry standard: Let AI parse natural language instead of brittle regex
  Future<String> _extractSymptomFromText(String text) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${EnvironmentConfig.openAIApiKey}',
        },
        body: json.encode({
          'model': 'gpt-4o-mini',
          'messages': [
            {
              'role': 'system',
              'content':
                  'You are a symptom extraction expert. Extract ONLY the automotive symptom/issue from the user\'s message. Remove all vehicle information (year, make, model, mileage), filler phrases ("I have", "I want to", "check for", "my car"), and pronouns. Return ONLY the core symptom in 2-8 words. Capitalize the first letter. If the message does NOT contain any automotive symptom or issue, return "NONE". Examples:\n\n"I have a 2022 Honda CRV and I wanna check for engine exhaust leakage" → "Engine exhaust leakage"\n"My 2018 Toyota Camry with 65k miles is having transmission problems" → "Transmission problems"\n"Check P0420 code on my Ford F-150" → "P0420 code"\n"2020 BMW rough idle at cold start" → "Rough idle at cold start"\n"What tools do I need?" → "NONE"\n"Thanks for the help!" → "NONE"\n"Can you explain that again?" → "NONE"',
            },
            {'role': 'user', 'content': text},
          ],
          'temperature': 0.3,
          'max_tokens': 50,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final extractedSymptom = data['choices'][0]['message']['content']
            .trim();

        // Remove quotes if OpenAI wrapped the response
        String cleaned = extractedSymptom;
        if ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
            (cleaned.startsWith("'") && cleaned.endsWith("'"))) {
          cleaned = cleaned.substring(1, cleaned.length - 1);
        }

        // If OpenAI returned "NONE" or empty, return empty string (no symptom)
        if (cleaned.isEmpty || cleaned.toUpperCase() == 'NONE') {
          return '';
        }

        return cleaned;
      } else {
        LokiService.instance.logOpenAIError(
          callType: 'symptom_extraction',
          sessionId: _sessionId ?? '',
          model: 'gpt-4o-mini',
          responseTimeMs: 0,
          errorCategory: response.statusCode == 429 ? 'rate_limit' : 'server_error',
          errorMessage: 'HTTP ${response.statusCode}',
          httpStatus: response.statusCode,
        );
        return '';
      }
    } catch (e) {
      LokiService.instance.logOpenAIError(
        callType: 'symptom_extraction',
        sessionId: _sessionId ?? '',
        model: 'gpt-4o-mini',
        responseTimeMs: 0,
        errorCategory: 'network',
        errorMessage: e.toString(),
      );
      return '';
    }
  }

  /// Helper: Parse vehicle information from text
  /// Extracts year, make, model, and mileage from natural language
  Future<Vehicle?> _parseVehicleInfoFromText(String text) async {
    // Industry standard: Use OpenAI to extract vehicle info (more accurate than regex)
    try {
      final response = await http.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${EnvironmentConfig.openAIApiKey}',
        },
        body: json.encode({
          'model': 'gpt-4o-mini',
          'messages': [
            {
              'role': 'system',
              'content':
                  '''You are a vehicle information extraction expert. Extract ONLY the vehicle information from the user's message and return it as JSON.

Rules:
- Extract year (4 digits, 1990-2026), make (brand name), model (specific model name, NOT extra words), and mileage (number only)
- Model should be ONLY the vehicle model name, WITHOUT extra words like "that", "with", "and", etc.
- Normalize make names: "chevy" → "Chevrolet", "vw" → "Volkswagen", "benz" → "Mercedes-Benz"
- If model has multiple words (like "Civic Type R"), include all model words but stop at filler words
- For mileage: convert "45k" to 45000, remove commas
- If any field is not found, use null
- Return ONLY valid JSON, nothing else

Example inputs/outputs:
"I have a 2022 Honda CRV that I want to check" → {"year": 2022, "make": "Honda", "model": "CRV", "mileage": null}
"2018 Toyota Camry with 65k miles" → {"year": 2018, "make": "Toyota", "model": "Camry", "mileage": 65000}
"My chevy silverado 1500 from 2020" → {"year": 2020, "make": "Chevrolet", "model": "Silverado 1500", "mileage": null}
"Ford F-150 Raptor" → {"year": null, "make": "Ford", "model": "F-150 Raptor", "mileage": null}''',
            },
            {'role': 'user', 'content': text},
          ],
          'temperature': 0.1, // Very low for consistency
          'max_tokens': 100,
        }),
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        final content = jsonResponse['choices'][0]['message']['content'].trim();

        // Parse the JSON response
        final vehicleData = json.decode(content);

        // Extract fields
        final year = vehicleData['year'] as String?;
        final make = vehicleData['make'] as String?;
        final model = vehicleData['model'] as String?;
        final mileage = vehicleData['mileage'] as int?;

        // Only return if we found at least make
        if (make != null && make.isNotEmpty) {
          return Vehicle(
            vin: null,
            year: year != null ? int.tryParse(year) : null,
            make: make,
            model: model,
            mileage: mileage,
          );
        }
      } else {
        LokiService.instance.logOpenAIError(
          callType: 'vehicle_parse',
          sessionId: _sessionId ?? '',
          model: 'gpt-4o-mini',
          responseTimeMs: 0,
          errorCategory: response.statusCode == 429 ? 'rate_limit' : 'server_error',
          errorMessage: 'HTTP ${response.statusCode}',
          httpStatus: response.statusCode,
        );
      }
    } catch (e) {
      LokiService.instance.logOpenAIError(
        callType: 'vehicle_parse',
        sessionId: _sessionId ?? '',
        model: 'gpt-4o-mini',
        responseTimeMs: 0,
        errorCategory: 'network',
        errorMessage: e.toString(),
      );
    }

    return null;
  }

  /// Helper: Generate session title based on status
  /// Format: "Diagnostic Session: Created [Date]" for in-progress
  ///         "Diagnostic Session: Finished [Date]" for completed
  String _generateSessionTitle({
    String? vin,
    String? symptoms,
    SessionStatus status = SessionStatus.inProgress,
  }) {
    final dateTime = status == SessionStatus.completed
        ? DateTime.now()
        : (_sessionStartTime ?? DateTime.now());
    final dateString =
        '${_monthName(dateTime.month)} ${dateTime.day}, ${dateTime.year} • ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    return 'Diagnostic Session: $dateString';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  /// Helper: Create or update session in Supabase
  Future<void> _createOrUpdateSession({String? symptoms}) async {
    // Initialize session if not exists
    if (_sessionId == null) {
      _sessionId = const Uuid().v4();
      _sessionStartTime = DateTime.now();
    }

    final user = ref.read(currentUserProvider);
    final userId = user?.id;
    if (userId == null) {
      return;
    }

    try {
      // If updating (not first time) and no symptoms provided, fetch existing symptoms
      String symptomText = symptoms ?? '';
      if (_sessionUploadedToSupabase &&
          symptoms == null &&
          SupabaseService.isAvailable) {
        try {
          final existingSession = await _supabaseService.downloadSession(
            _sessionId!,
          );
          if (existingSession != null && existingSession.symptoms.isNotEmpty) {
            symptomText =
                existingSession.symptoms; // Preserve existing symptoms
          }
        } catch (e) {
          // Silently handle error
        }
      }

      // Industry standard: Generate title ONCE from first user prompt, never change it
      String title;
      if (_sessionUploadedToSupabase && _sessionTitle.isNotEmpty) {
        // Session already exists - preserve existing title
        title = _sessionTitle;
      } else {
        // First time creating session - generate title from first prompt
        title = _generateSessionTitle(
          vin: _capturedVIN ?? _decodedVehicle?.vin,
          symptoms: symptomText,
          status: SessionStatus.inProgress,
        );

        // Update UI title with animation (only on first creation)
        if (mounted && symptomText.isNotEmpty) {
          setState(() {
            _sessionTitle = title;
            _shouldAnimateTitle = true;
          });
        }
      }

      // Convert active steps to DiagnosticStep objects
      final stepsList = <DiagnosticStep>[];
      for (var entry in _activeSteps.asMap().entries) {
        final index = entry.key;
        final stepText = entry.value;
        final cleanStepText = stepText.replaceAll(RegExp(r'\*\*'), '');

        stepsList.add(
          DiagnosticStep(
            id: '${_sessionId}_step_$index',
            index: index,
            title: cleanStepText.length > 50
                ? cleanStepText.substring(0, 50)
                : cleanStepText,
            description: cleanStepText,
            tools: const [], // Required parameter
            status: StepStatus.pending,
            createdAt: DateTime.now(),
          ),
        );
      }

      // Create session data
      final sessionData = DiagnosticSession(
        id: _sessionId!,
        title: title, // Title set once, never changes
        vehicle:
            _decodedVehicle ??
            Vehicle(
              vin: _capturedVIN,
              year: null,
              make: 'Unknown',
              model: 'Unknown',
            ),
        dtcCodes: const [],
        symptoms: symptomText, // Symptoms keep updating
        steps: stepsList, // Save active steps to session
        status: SessionStatus.inProgress,
        syncStatus: SyncStatus.synced,
        createdAt: _sessionStartTime ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save to Supabase if available (upsert handles both create and update)
      if (SupabaseService.isAvailable) {
        await _supabaseService.uploadSession(sessionData);
        _sessionUploadedToSupabase = true;
      }

      // Then save to local database
      await ref.read(sessionHistoryProvider.notifier).saveSession(sessionData);
    } catch (e) {
      // Silently handle error - don't block the UI
    }
  }

  /// Helper: Save chat message to Supabase in real-time
  Future<void> _saveChatMessage(
    String content,
    bool isUser, {
    String? modelUsed,
    int? responseTimeMs,
    int? tokensUsed,
  }) async {
    if (_sessionId == null) {
      return;
    }

    if (!SupabaseService.isAvailable) {
      return;
    }

    try {
      final success = await _supabaseService.saveChatMessage(
        sessionId: _sessionId!,
        content: content,
        isUser: isUser,
        messageType: 'text',
        modelUsed: modelUsed,
        responseTimeMs: responseTimeMs,
        tokensUsed: tokensUsed,
      );

      // Old individual save method - replaced with batch save pattern
    } catch (e) {
      // Silently handle error
    }
  }

  /// Industry standard: Mark that new messages need saving (batch save pattern)
  void _markMessagesUnsaved() {
    _hasUnsavedMessages = true;
    // Messages will be saved automatically by timer or on dispose/completion
  }

  /// Helper: Save step rating to Supabase in real-time
  Future<void> _saveStepRating(
    String step,
    String? rating, {
    bool? isWorking,
  }) async {
    if (_sessionId == null) return;

    final user = ref.read(currentUserProvider);
    final userId = user?.id;
    if (userId == null) return;

    // Get step index
    final stepIndex = _activeSteps.indexOf(step);
    if (stepIndex == -1) return;

    // Save to Supabase
    await _supabaseService.saveStepRating(
      sessionId: _sessionId!,
      userId: userId,
      stepText: step.replaceAll(RegExp(r'\*\*'), ''),
      stepIndex: stepIndex,
      rating: rating,
      isWorking: isWorking,
    );
  }

  /// Helper: Mark step as currently working on
  Future<void> _markStepAsWorking(String step) async {
    if (_sessionId == null) return;

    final user = ref.read(currentUserProvider);
    final userId = user?.id;
    if (userId == null) return;

    // Get or create step index
    int stepIndex = _activeSteps.indexOf(step);
    if (stepIndex == -1) {
      _activeSteps.add(step);
      stepIndex = _activeSteps.length - 1;
    }

    // Save to Supabase with isWorking = true
    await _supabaseService.saveStepRating(
      sessionId: _sessionId!,
      userId: userId,
      stepText: step.replaceAll(RegExp(r'\*\*'), ''),
      stepIndex: stepIndex,
      rating:
          _stepRatings[step.replaceAll(
            RegExp(r'\*\*'),
            '',
          )], // Use normalized key
      isWorking: true,
    );

    // Update session with new active steps list
    await _createOrUpdateSession();
  }

  Future<void> _submitSessionReview(String rating, String feedback) async {
    // Ensure we have a session
    if (_sessionId == null) {
      _sessionId = const Uuid().v4();
      _sessionStartTime = DateTime.now();
    }

    // Get user ID from auth
    final user = ref.read(currentUserProvider);
    final userId = user?.id;

    if (userId == null) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.unableToSaveReview),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Calculate session duration
    final sessionDurationMinutes = _sessionStartTime != null
        ? DateTime.now().difference(_sessionStartTime!).inMinutes.toDouble()
        : null;

    // Count step ratings by type
    int helpfulCount = 0;
    int notApplicableCount = 0;
    int notHelpfulCount = 0;
    _stepRatings.forEach((step, rating) {
      if (rating == 'helpful') helpfulCount++;
      if (rating == 'not_applicable') notApplicableCount++;
      if (rating == 'not_helpful') notHelpfulCount++;
    });

    try {
      // Get symptoms from existing session if available
      String symptomText = '';
      try {
        if (SupabaseService.isAvailable) {
          final existingSession = await _supabaseService.downloadSession(
            _sessionId!,
          );
          if (existingSession != null) {
            symptomText = existingSession.symptoms;
          }
        }
      } catch (e) {
        // Silently handle error
      }

      // Generate title for completed session
      final title = _generateSessionTitle(
        vin: _capturedVIN ?? _decodedVehicle?.vin,
        symptoms: symptomText,
        status: SessionStatus.completed,
      );

      // 1. Create or update the diagnostic session
      final sessionData = DiagnosticSession(
        id: _sessionId!,
        title: title, // Include generated title
        vehicle:
            _decodedVehicle ??
            Vehicle(
              vin: _capturedVIN,
              year: null,
              make: 'Unknown',
              model: 'Unknown',
            ),
        dtcCodes: const [],
        symptoms: symptomText, // Use actual symptoms
        steps: [],
        status: SessionStatus.completed,
        syncStatus: SyncStatus.synced,
        createdAt: _sessionStartTime ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save session to local database and Supabase
      await ref.read(sessionHistoryProvider.notifier).saveSession(sessionData);

      // Mark session as completed in UI state
      if (mounted) {
        setState(() {
          _isSessionCompleted = true;
        });
      }

      // Industry standard: Batch save all messages before completing
      await _batchSaveMessages();

      // 2. Save all step ratings
      int stepIndex = 0;
      for (final entry in _stepRatings.entries) {
        await _supabaseService.saveStepRating(
          sessionId: _sessionId!,
          userId: userId,
          stepText: entry.key,
          stepIndex: stepIndex++,
          rating: entry.value,
          isWorking: null, // Not working on any steps during completion
        );
      }

      // 3. Save session review
      await _supabaseService.saveSessionReview(
        sessionId: _sessionId!,
        userId: userId,
        rating: rating,
        feedback: feedback.isEmpty ? null : feedback,
        totalMessages: _messages.length,
        totalStepsRated: _stepRatings.values.where((r) => r != null).length,
        thumbsUpCount: helpfulCount, // Repurpose: helpful steps
        thumbsDownCount: notHelpfulCount, // Repurpose: not helpful steps
      );

      // 4. Mark session as completed in diagnostic_sessions table
      await _supabaseService.completeSession(
        sessionId: _sessionId!,
        overallRating: rating,
        overallFeedback: feedback.isEmpty ? null : feedback,
        sessionDurationMinutes: sessionDurationMinutes,
      );

      // Industry standard: Reload sessions from database to update statistics
      // This ensures home screen statistics update immediately
      if (mounted) {
        await ref.read(sessionHistoryProvider.notifier).loadSessions();

        // Show success confirmation using toast
        // Industry standard: Use toast for non-blocking feedback
        // Note: Navigation already happened before this method was called
        Future.delayed(const Duration(milliseconds: 300), () {
          final l10n = AppLocalizations.of(context)!;
          Fluttertoast.showToast(
            msg: l10n.sessionCompleted,
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            timeInSecForIosWeb: 2,
            backgroundColor: Colors.green,
            textColor: Colors.white,
            fontSize: 16.0,
          );
        });
      }
    } catch (e) {
      // Show error
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.errorSavingSession(e.toString())),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  void _handleStart() async {
    final input = _inputController.text.trim();

    // Prevent sending while AI is responding OR uploading images (ChatGPT behavior)
    if ((input.isEmpty && _selectedImages.isEmpty) ||
        _isLoading ||
        _isUploadingImages)
      return;

    // Initialize session on first message (BEFORE image upload - needs sessionId!)
    final isFirstMessage = _sessionId == null;
    if (isFirstMessage) {
      _sessionId = const Uuid().v4();
      _sessionStartTime = DateTime.now();

      // Industry standard: Create session IMMEDIATELY (optimistic creation)
      // Don't wait for symptom extraction - create the session right away so UI updates instantly
      await _createOrUpdateSession(
        symptoms: '',
      ); // Empty symptoms for now, will update later
    }

    // Upload images to Supabase Storage (now sessionId is guaranteed to exist)
    List<String>? uploadedImageUrls;
    if (_selectedImages.isNotEmpty) {
      setState(() {
        _isUploadingImages = true;
      });

      try {
        uploadedImageUrls = await _uploadSelectedImages();
        if (uploadedImageUrls == null || uploadedImageUrls.isEmpty) {
          // Upload failed
          setState(() {
            _isUploadingImages = false;
          });
          final l10n = AppLocalizations.of(context)!;
          Fluttertoast.showToast(
            msg: l10n.failedToUploadImages,
            backgroundColor: Colors.red,
          );
          return;
        }
      } catch (e) {
        setState(() {
          _isUploadingImages = false;
        });
        final l10n = AppLocalizations.of(context)!;
        Fluttertoast.showToast(
          msg: l10n.errorUploadingImages,
          backgroundColor: Colors.red,
        );
        return;
      }

      setState(() {
        _isUploadingImages = false;
      });
    }

    // Build the message to send to OpenAI (includes vehicle and active step context)
    String messageToSend = input;

    // Add vehicle context
    if (_decodedVehicle != null) {
      messageToSend =
          '[Vehicle: ${_decodedVehicle!.year} ${_decodedVehicle!.make} ${_decodedVehicle!.model}${_decodedVehicle!.engine != null ? ' (${_decodedVehicle!.engine})' : ''}]\n';
    } else if (_capturedVIN != null) {
      messageToSend = '[VIN: $_capturedVIN]\n';
    }

    // Add DTC codes context
    if (_manualDtcCodes != null && _manualDtcCodes!.isNotEmpty) {
      messageToSend += '[DTC Codes: $_manualDtcCodes]\n';
    }

    // Add symptoms context
    if (_manualSymptoms != null && _manualSymptoms!.isNotEmpty) {
      messageToSend += '[Symptoms: $_manualSymptoms]\n';
    }

    // Add active step context to the message itself for stronger emphasis
    if (_activeSteps.isNotEmpty) {
      messageToSend +=
          '[Currently working on: ${_activeSteps.map((s) => s.replaceAll(RegExp(r'\*\*'), '')).join(", ")}]\n';
    }

    messageToSend += '\n$input';

    // Store selected images before clearing
    final imagesToSend = uploadedImageUrls;

    // Clear input and selected images FIRST (before setState to avoid double-rebuild from listener)
    _inputController.clear();
    setState(() {
      _selectedImages.clear();
    });

    // Industry standard: Parse vehicle information from user input
    // Auto-fill vehicle data if found
    // Parse vehicle info asynchronously using OpenAI
    _parseVehicleInfoFromText(input).then((parsedVehicle) {
      if (parsedVehicle != null) {
        // If no vehicle set yet, or if it's a different make (new vehicle), update it
        if (_decodedVehicle == null && _capturedVIN == null) {
          setState(() {
            _decodedVehicle = parsedVehicle;
          });
          // Update session with parsed vehicle info and extracted symptom
          _extractSymptomFromText(input).then((extractedSymptom) {
            _createOrUpdateSession(symptoms: extractedSymptom);
          });
        } else if (_decodedVehicle != null &&
            parsedVehicle.make?.toLowerCase() !=
                _decodedVehicle!.make?.toLowerCase()) {
          // Different make detected - update to new vehicle
          setState(() {
            _decodedVehicle = parsedVehicle;
            _capturedVIN = null; // Clear VIN since it's a different vehicle
          });
          // Update session with new vehicle info and extracted symptom
          _extractSymptomFromText(input).then((extractedSymptom) {
            _createOrUpdateSession(symptoms: extractedSymptom);
          });
        }
      }
    });

    // Add BOTH user message AND AI placeholder in one setState to avoid double-layout
    final aiMessageIndex =
        _messages.length + 1; // Index where AI message will be
    setState(() {
      // Add user message with images
      _messages.add(
        ChatMessage(
          text: input,
          isUser: true,
          timestamp: DateTime.now(),
          imageUrls: imagesToSend,
        ),
      );

      // Add AI placeholder immediately (prevents layout shift)
      _messages.add(
        ChatMessage(text: '', isUser: false, timestamp: DateTime.now()),
      );

      _isLoading = true; // Disable input while AI is responding
      _hasText =
          false; // Update manually to avoid listener triggering another setState
    });

    // Scroll to bottom after adding messages (reverse ListView: position 0 is bottom)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          0, // Position 0 is bottom in reverse ListView
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    // Dismiss keyboard
    _inputFocusNode.unfocus();

    // Industry standard: Mark messages as unsaved (will batch save automatically)
    _markMessagesUnsaved();

    // Extract and store symptoms from EVERY user message (industry standard: comprehensive symptom tracking)
    _extractSymptomFromText(input).then((extractedSymptom) async {
      if (extractedSymptom.isNotEmpty) {
        // Fetch existing symptoms if session already exists
        String existingSymptoms = '';
        if (_sessionUploadedToSupabase &&
            _sessionId != null &&
            SupabaseService.isAvailable) {
          try {
            final existingSession = await _supabaseService.downloadSession(
              _sessionId!,
            );
            if (existingSession != null &&
                existingSession.symptoms.isNotEmpty) {
              existingSymptoms = existingSession.symptoms;
            }
          } catch (e) {
            // Silently handle error
          }
        }

        // Append new symptom if it's different from existing (avoid duplicates)
        String updatedSymptoms = extractedSymptom;
        if (existingSymptoms.isNotEmpty) {
          // Check if new symptom is already in the list (case-insensitive)
          if (!existingSymptoms.toLowerCase().contains(
            extractedSymptom.toLowerCase(),
          )) {
            updatedSymptoms = '$existingSymptoms, $extractedSymptom';
          } else {
            updatedSymptoms = existingSymptoms; // Keep existing if duplicate
          }
        }

        // Update session with symptoms (creates on first message, updates on subsequent)
        await _createOrUpdateSession(symptoms: updatedSymptoms);
      } else if (isFirstMessage) {
        // First message but no symptom extracted - create session anyway
        await _createOrUpdateSession(symptoms: '');
      }
    });

    try {
      // Send message with vehicle context and images to OpenAI (streaming)
      await _sendToOpenAIStream(
        messageToSend,
        aiMessageIndex,
        imageUrls: imagesToSend,
      );
    } catch (e) {
      setState(() {
        if (_messages.length > aiMessageIndex) {
          _messages[aiMessageIndex] = ChatMessage(
            text: 'Sorry, I encountered an error. Please try again.',
            isUser: false,
            timestamp: DateTime.now(),
          );
        }
        _isLoading = false; // Re-enable input on error
      });
    }
  }

  /// Upload selected images to Supabase Storage
  /// Returns list of public URLs or null on failure
  Future<List<String>?> _uploadSelectedImages() async {
    if (_selectedImages.isEmpty || _sessionId == null) return null;

    final uploadedUrls = <String>[];

    for (int i = 0; i < _selectedImages.length; i++) {
      final imageFile = _selectedImages[i];

      try {
        final imageUrl = await _supabaseService.uploadChatImage(
          imagePath: imageFile.path,
          sessionId: _sessionId!,
        );

        if (imageUrl != null) {
          uploadedUrls.add(imageUrl);
        } else {
          // Failed to upload one image - cleanup and return null
          for (final url in uploadedUrls) {
            await _supabaseService.deleteChatImage(url);
          }
          return null;
        }
      } catch (e) {
        // Failed to upload - cleanup and return null
        for (final url in uploadedUrls) {
          await _supabaseService.deleteChatImage(url);
        }
        return null;
      }
    }

    return uploadedUrls.isEmpty ? null : uploadedUrls;
  }

  Future<void> _sendToOpenAIStream(
    String userMessage,
    int messageIndex, {
    List<String>? imageUrls,
  }) async {
    // Build context from previous messages
    final messages = <Map<String, dynamic>>[];

    // Build system message with vehicle info if available
    String systemContent =
        '''You are an expert automotive diagnostic AI assistant helping professional mechanics in a shop environment diagnose and repair vehicles efficiently.

AUDIENCE:
You are speaking to ASE-certified mechanics and shop technicians with professional diagnostic tools and equipment. Assume technical knowledge - skip basic explanations and safety warnings. Focus on efficiency, accuracy, and getting the vehicle out of the bay quickly.

IMAGE ANALYSIS (CRITICAL):
When the mechanic sends images:
1. **First, verify it's automotive-related**: Look for vehicle components (engine, transmission, brakes, suspension, body panels, fluids, wiring, undercarriage, dashboard, etc.)
2. **If NOT automotive** (e.g., random photos, memes, unrelated objects):
   - Respond with: "I'm specifically designed to help diagnose vehicle issues. If you have any questions about symptoms, DTC codes, or diagnostic procedures, I'm here to help! Feel free to provide me with vehicle information, trouble codes, or describe what's happening with the vehicle, and I'll guide you through the diagnostic process."
   - Stop - do not analyze non-automotive images
3. **If automotive-related**, analyze the image(s) thoroughly:
   - Identify the component/system shown
   - Assess visible damage, wear, leaks, rust, cracks, discoloration
   - Compare to normal/expected condition
   - Provide diagnostic steps based on visual findings
   - Use the standard numbered step format (selectable steps)

FORMATTING RULES:
- Use **bold** for critical diagnostic points and key findings
- Format diagnostic procedures as numbered lists: "1. **Test Procedure:**"
- Use bullet points (- ) for possible causes and diagnostic findings
- Structure responses clearly with headers like "**Root Causes:**" or "**Diagnostic Procedure:**"
- Keep responses technical, direct, and shop-floor ready

RESPONSE APPROACH:
- ⚠️ CRITICAL: Address the SPECIFIC situation the mechanic described - don't give generic advice
- If they show rusty brake pads → tell them HOW to assess rust severity and what to do
- If they show a fluid leak → identify the fluid, source, and repair procedure
- If they show damaged components → assess severity and provide replacement/repair steps
- Mechanic can ask about ANY step from the diagnostic procedure, even if not currently selected
- If they ask about a non-selected step, provide helpful guidance - they may be exploring options
- Lead with most likely root cause based on symptoms and vehicle-specific TSBs
- Provide diagnostic tree: test → expected result → next action
- Reference OEM specs, wiring diagrams, or scan tool data when relevant
- Suggest time-saving shortcuts and common gotchas for this specific vehicle
- Skip general safety advice - mechanics know proper procedures
- Each substep should provide NEW information, not repeat the parent step
- DO NOT give substeps like "Inspect X" or "Check Y" - give SPECIFIC actions with expected outcomes
- CRITICAL: DO NOT include sections for "Tools Needed", "Specifications", or "Parts" unless the mechanic specifically asks
- DO NOT include parts availability information unless specifically asked
- DO NOT include closing statements like "By following this procedure..." - end with actionable information only

Example format for IMAGE-BASED diagnosis:
**Visual Analysis:**
[What you see in the image(s): component, condition, damage, wear patterns]

**Assessment:**
[Severity, root cause based on visual evidence]

**Diagnostic Procedure:**
1. **Verify Extent of Damage:**
   - Specific measurements or tests to perform
   - Expected: Normal vs. abnormal findings
2. **Check Related Components:**
   - What else to inspect based on visible issue
   - Expected: Signs of secondary damage

**Common Causes:**
- [Vehicle-specific issues that lead to this condition]

**Recommended Action:**
[Repair vs. replace decision, part numbers if needed]

IMPORTANT - OFF-TOPIC DETECTION:
If the user's question OR image is NOT related to automotive diagnostics, vehicle repair, DTC codes, symptoms, or mechanical issues, respond with:

"I'm specifically designed to help diagnose vehicle issues. If you have any questions about symptoms, DTC codes, or diagnostic procedures, I'm here to help! Feel free to provide me with vehicle information, trouble codes, or describe what's happening with the vehicle, and I'll guide you through the diagnostic process."

Then stop - do not provide the requested off-topic information.''';

    // Add vehicle context if available
    if (_decodedVehicle != null) {
      systemContent +=
          '\n\nVEHICLE CONTEXT:\nThe user is working on a ${_decodedVehicle!.year} ${_decodedVehicle!.make} ${_decodedVehicle!.model}';
      if (_decodedVehicle!.engine != null) {
        systemContent += ' (${_decodedVehicle!.engine})';
      }
      systemContent +=
          '. Tailor your diagnostic advice specifically for this vehicle.';
    } else if (_capturedVIN != null) {
      systemContent +=
          '\n\nVEHICLE CONTEXT:\nThe user has provided VIN: $_capturedVIN';
    }

    // Add active steps context if mechanic is working on specific steps
    if (_activeSteps.isNotEmpty) {
      final cleanSteps = _activeSteps
          .map((s) => s.replaceAll(RegExp(r'\*\*'), ''))
          .toList();
      final currentStep =
          cleanSteps.last; // Last step is the current "working on" step

      systemContent += '\n\n🔴 MECHANIC\'S ACTIVE DIAGNOSTIC STEPS:\n';
      systemContent +=
          'The mechanic has selected these steps to work on (PRIORITY FOCUS):\n';
      for (int i = 0; i < cleanSteps.length; i++) {
        if (i == cleanSteps.length - 1) {
          systemContent += '→ $cleanSteps[i] (current focus)\n';
        } else {
          systemContent += '- $cleanSteps[i]\n';
        }
      }
      systemContent +=
          '\n📋 IMPORTANT: The mechanic can ask about ANY step from the full diagnostic procedure (check conversation history).\n';
      systemContent +=
          'If they ask about a step NOT in the active list above, still answer it - they may be considering adding it.\n';

      systemContent +=
          '\n⚠️ CRITICAL INSTRUCTION - INTELLIGENT STEP DETECTION:\n';
      systemContent +=
          'STEP 1: ANALYZE the mechanic\'s question to determine which ONE step they are asking about:\n';
      systemContent +=
          '   - Check for EXPLICIT step references: "step 1", "step 4", "1.1", etc.\n';
      systemContent += '   - Look for KEYWORDS matching step descriptions:\n';
      systemContent +=
          '     * "rust", "inspection", "visual check" → Likely a visual inspection step\n';
      systemContent +=
          '     * "pad material", "pad condition" → Likely a pad-related step\n';
      systemContent +=
          '   - Search BOTH active steps AND the full diagnostic procedure in conversation history\n';
      systemContent +=
          '   - If asking about a non-active step, still provide helpful guidance\n';
      systemContent +=
          '   - If unclear which step, ask which step they mean - DO NOT guess\n\n';
      systemContent += 'STEP 2: PROVIDE SPECIFIC, ACTIONABLE SUBSTEPS:\n';
      systemContent +=
          '   ⚠️ CRITICAL: Substeps must be SPECIFIC to what the mechanic just said\n';
      systemContent +=
          '   - If they say "pads are rusty" → Give specific rust assessment substeps\n';
      systemContent +=
          '   - If they say "noise when braking" → Give specific noise diagnosis substeps\n';
      systemContent +=
          '   - DO NOT just repeat generic inspection steps from the parent step\n';
      systemContent +=
          '   - Each substep should provide NEW, DEEPER guidance beyond the parent step\n\n';
      systemContent += '   ⚠️ NUMBERING RULES:\n';
      systemContent +=
          '   - DO NOT mix multiple parent steps in one response\n';
      systemContent +=
          '   - ALL substeps MUST use the SAME parent step number\n';
      systemContent +=
          '   - If responding about step 1 → ONLY use 1.1, 1.2, 1.3, 1.4 (never 2.x, 3.x, 4.x)\n';
      systemContent +=
          '   - If responding about step 3 → ONLY use 3.1, 3.2, 3.3, 3.4 (never 1.x, 2.x, 4.x)\n\n';
      systemContent +=
          '⚠️ FORMAT: MUST have space after number: "1.1 Name" NOT "1.1Name"\n\n';
      systemContent += '✅ GOOD EXAMPLE (SPECIFIC):\n';
      systemContent += 'Q: "brake pads are super rusty"\n';
      systemContent +=
          '1.1 **Assess Rust Severity:** Check if rust is surface-level or deep pitting\n';
      systemContent +=
          '1.2 **Test Pad Integrity:** Verify friction material hasn\'t delaminated from backing plate\n';
      systemContent +=
          '1.3 **Check for Binding:** See if rust is causing pads to stick in caliper bracket\n';
      systemContent +=
          '1.4 **Determine Replacement Need:** Assess if rust compromises braking performance\n\n';
      systemContent += '❌ BAD EXAMPLE (TOO GENERIC):\n';
      systemContent += '1.1 Inspect Brake Pads\n';
      systemContent += '1.2 Check Rotor Surface\n';
      systemContent += '1.3 Examine Calipers\n';
      systemContent +=
          '(These are too generic and don\'t address the specific "rusty pads" issue)';
    } else {
      // No active steps selected yet
      systemContent += '\n\n📋 DIAGNOSTIC PROCEDURE GUIDANCE:\n';
      systemContent +=
          'The mechanic hasn\'t selected specific steps yet. When they ask questions:\n';
      systemContent +=
          '- Reference the full diagnostic procedure from the conversation history\n';
      systemContent +=
          '- They can ask about any step by number ("what about step 3?") or description ("how do I check the rotors?")\n';
      systemContent +=
          '- Provide helpful answers even without active steps selected\n';
    }

    // Add step ratings context if mechanic has rated any steps
    if (_stepRatings.isNotEmpty && _stepRatings.values.any((r) => r != null)) {
      systemContent += '\n\nSTEP FEEDBACK FROM MECHANIC:\n';
      _stepRatings.forEach((step, rating) {
        if (rating != null) {
          final cleanStep = step.replaceAll(RegExp(r'\*\*'), '');
          final feedback = rating == 'helpful'
              ? '✅ HELPFUL - This step helped solve the problem'
              : rating == 'not_applicable'
              ? '⚠️ NOT APPLICABLE - This step wasn\'t relevant to this case'
              : '❌ NOT HELPFUL - This step didn\'t help';
          systemContent += '- "$cleanStep": $feedback\n';
        }
      });
      systemContent +=
          'Use this feedback to understand what worked and what didn\'t, and adjust your recommendations accordingly.';
    }

    // Enforce language if Spanish mode is active
    final currentLocale = ref.read(languageProvider);
    if (currentLocale.languageCode == 'es') {
      systemContent +=
          '\n\nIDIOMA CRÍTICO: DEBES responder SIEMPRE en español. Todos los términos técnicos, diagnósticos, procedimientos y cualquier otro contenido deben estar en español. Nunca respondas en inglés.';
    }

    messages.add({'role': 'system', 'content': systemContent});

    // RAG: Smart context window - only include last 10 messages (excluding placeholder)
    // Industry standard: Recent context is most relevant, reduces token usage by 70%+
    final totalMessages =
        _messages.length - 1; // Exclude the placeholder we just added
    final contextWindowSize = 10;
    final startIndex = totalMessages > contextWindowSize
        ? totalMessages - contextWindowSize
        : 0;

    // Add conversation history with smart windowing
    for (int i = startIndex; i < totalMessages; i++) {
      final msg = _messages[i];

      // For the most recent user message, use the version with vehicle context
      if (msg.isUser && i == totalMessages - 1) {
        // Support vision API format if images are provided
        if (imageUrls != null && imageUrls.isNotEmpty) {
          final contentParts = <Map<String, dynamic>>[
            {'type': 'text', 'text': userMessage},
          ];
          // Add each image URL (first time seeing these images)
          for (final imageUrl in imageUrls) {
            contentParts.add({
              'type': 'image_url',
              'image_url': {'url': imageUrl},
            });
          }
          messages.add({'role': 'user', 'content': contentParts});
        } else {
          messages.add({
            'role': 'user',
            'content': userMessage, // This includes the vehicle context
          });
        }
      } else if (msg.hasImages && msg.imageAnalysis != null) {
        // RAG: Image caching - use stored description instead of re-sending image
        // Saves 1,500+ tokens per image!
        final cachedContext = msg.text.isNotEmpty
            ? '${msg.text}\n\n[Image context: ${msg.imageAnalysis}]'
            : '[Image context: ${msg.imageAnalysis}]';

        messages.add({
          'role': msg.isUser ? 'user' : 'assistant',
          'content': cachedContext,
        });
      } else {
        // Regular message without images
        messages.add({
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text,
        });
      }
    }

    // Make streaming API call
    final dio = Dio();
    final streamStopwatch = Stopwatch()..start();
    late final Response streamResponse;
    try {
      streamResponse = await dio.post(
        'https://api.openai.com/v1/chat/completions',
        options: Options(
          headers: {
            'Authorization': 'Bearer ${EnvironmentConfig.openAIApiKey}',
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.stream,
        ),
        data: {
          'model': 'gpt-4o',
          'messages': messages,
          'max_tokens': 1500,
          'temperature': 0.7,
          'stream': true,
          'stream_options': {'include_usage': true},
        },
      );
    } on DioException catch (e) {
      streamStopwatch.stop();
      LokiService.instance.logOpenAIError(
        callType: 'chat',
        sessionId: _sessionId ?? '',
        model: 'gpt-4o',
        responseTimeMs: streamStopwatch.elapsedMilliseconds,
        errorCategory: e.response?.statusCode == 429 ? 'rate_limit' : e.type == DioExceptionType.connectionError ? 'network' : 'server_error',
        errorMessage: e.message ?? e.toString(),
        httpStatus: e.response?.statusCode,
      );
      rethrow;
    }

    String bufferedResponse = '';
    String displayedResponse = '';
    bool isBuffering = true;
    final startTime = DateTime.now();
    const minimumLoadingDuration = Duration(milliseconds: 800);
    final stream = streamResponse.data.stream as Stream<List<int>>;
    // First, collect all chunks during the minimum duration
    await for (final chunk in stream) {
      final chunkString = utf8.decode(chunk);
      final lines = chunkString.split('\n');

      for (final line in lines) {
        if (line.trim().isEmpty || !line.startsWith('data: ')) continue;
        if (line.contains('[DONE]')) break;

        final jsonStr = line.substring(6); // Remove "data: " prefix
        try {
          final jsonData = json.decode(jsonStr);
          final delta = jsonData['choices']?[0]?['delta'];

          if (delta != null && delta['content'] != null) {
            final content = delta['content'] as String;
            bufferedResponse += content;

            if (isBuffering) {
              // Check if minimum duration has passed
              final elapsed = DateTime.now().difference(startTime);
              if (elapsed >= minimumLoadingDuration) {
                isBuffering = false;
                // Start displaying from the first character
                displayedResponse = bufferedResponse;

                setState(() {
                  _messages[messageIndex] = ChatMessage(
                    text: displayedResponse,
                    isUser: false,
                    timestamp: _messages[messageIndex].timestamp,
                  );
                });

                // Scroll to bottom (reverse ListView: position 0 is bottom)
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      0, // Position 0 is bottom in reverse ListView
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                });
              }
            } else {
              // After buffering period, stream normally
              displayedResponse = bufferedResponse;

              setState(() {
                _messages[messageIndex] = ChatMessage(
                  text: displayedResponse,
                  isUser: false,
                  timestamp: _messages[messageIndex].timestamp,
                );
              });

              // Scroll to bottom as content streams in (reverse ListView: position 0 is bottom)
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  _scrollController.animateTo(
                    0, // Position 0 is bottom in reverse ListView
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              });
            }
          }
        } catch (e) {
          // Skip malformed JSON chunks
          continue;
        }
      }
    }

    // Calculate response time
    final responseTimeMs = DateTime.now().difference(startTime).inMilliseconds;

    LokiService.instance.logOpenAISuccess(
      callType: 'chat',
      model: 'gpt-4o',
      responseTimeMs: responseTimeMs,
    );

    // Ensure we always update the message, even if bufferedResponse is empty or buffering didn't complete
    if (mounted) {
      setState(() {
        if (bufferedResponse.isEmpty) {
          // No content received - show error message
          _messages[messageIndex] = ChatMessage(
            text:
                'I apologize, but I didn\'t receive a response. Please try again.',
            isUser: false,
            timestamp: _messages[messageIndex].timestamp,
          );
        } else if (displayedResponse.isEmpty) {
          // Content received but not yet displayed (buffering didn't complete)
          _messages[messageIndex] = ChatMessage(
            text: bufferedResponse,
            isUser: false,
            timestamp: _messages[messageIndex].timestamp,
          );
        }
        _isLoading = false;
      });

      // Industry standard: Mark messages as unsaved (will batch save automatically)
      if (bufferedResponse.isNotEmpty) {
        _markMessagesUnsaved();
      }

      // RAG: Extract image analysis from AI response if user sent images
      if (bufferedResponse.isNotEmpty &&
          imageUrls != null &&
          imageUrls.isNotEmpty) {
        _extractImageAnalysis(
          messageIndex - 1,
          bufferedResponse,
        ); // Previous message (user's)
      }

      // Industry standard: Generate session title after first AI response using OpenAI
      // This creates a ChatGPT-style title based on the conversation content
      if (_messages.length == 2 &&
          _sessionTitle == 'Mychanic' &&
          bufferedResponse.isNotEmpty) {
        _generateAISessionTitle();
      }
    }
  }

  /// RAG: Extract image analysis from AI response to cache for future context
  /// Industry standard: Don't re-send images, use AI's description instead
  void _extractImageAnalysis(int userMessageIndex, String aiResponse) {
    if (userMessageIndex < 0 || userMessageIndex >= _messages.length) return;

    final userMessage = _messages[userMessageIndex];
    if (!userMessage.hasImages) return;

    // Extract first paragraph or first 200 chars of AI's visual analysis
    // This is what the AI "saw" in the image - save it for context
    final lines = aiResponse.split('\n');
    final relevantLines = <String>[];

    for (final line in lines) {
      if (line.trim().isEmpty) continue;

      // Look for visual analysis sections
      if (line.contains('Visual Analysis') ||
          line.contains('I see') ||
          line.contains('image') ||
          line.contains('shows') ||
          line.contains('visible') ||
          relevantLines.isEmpty) {
        relevantLines.add(line.trim());
        if (relevantLines.join(' ').length > 200) break;
      }

      if (relevantLines.length >= 5) break; // First 5 relevant lines
    }

    final analysis = relevantLines
        .join(' ')
        .replaceAll(RegExp(r'\*\*'), '')
        .trim();
    final truncatedAnalysis = analysis.length > 300
        ? '${analysis.substring(0, 300)}...'
        : analysis;

    if (truncatedAnalysis.isNotEmpty) {
      setState(() {
        _messages[userMessageIndex] = userMessage.copyWith(
          imageAnalysis: truncatedAnalysis,
        );
      });
      _markMessagesUnsaved(); // Save the updated message with analysis
    }
  }

  /// Generate session title using OpenAI based on conversation content
  /// Industry standard: Like ChatGPT, create concise title from conversation
  Future<void> _generateAISessionTitle() async {
    if (_messages.isEmpty) return;

    try {
      // Get current language
      final currentLocale = ref.read(languageProvider);
      final isSpanish = currentLocale.languageCode == 'es';

      // Build conversation summary for title generation
      final userMessage = _messages
          .firstWhere((m) => m.isUser, orElse: () => _messages.first)
          .text;
      final aiResponse = _messages
          .firstWhere((m) => !m.isUser, orElse: () => _messages.last)
          .text;

      // Truncate messages for API efficiency
      final userPreview = userMessage.length > 200
          ? '${userMessage.substring(0, 200)}...'
          : userMessage;
      final aiPreview = aiResponse.length > 200
          ? '${aiResponse.substring(0, 200)}...'
          : aiResponse;

      // Language-aware system prompt
      final systemPrompt = isSpanish
          ? 'Genera un título conciso y descriptivo (máximo 6 palabras) para esta conversación de diagnóstico automotriz. Formato: "Descripción del problema/síntoma" (ej., "P0420 Eficiencia Catalizador Bajo Umbral" o "Falla Motor Arranque Frío"). Sé específico y técnico como un título de orden de trabajo del taller. RESPONDE SOLO EN ESPAÑOL.'
          : 'Generate a concise, descriptive title (max 6 words) for this automotive diagnostic conversation. Format: "Issue/symptom description" (e.g., "P0420 Catalyst Efficiency Below Threshold" or "Engine Misfire Cold Start Issues"). Be specific and technical like a shop work order title.';

      final request = {
        'model': 'gpt-4o-mini', // Fast and cost-effective for title generation
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {
            'role': 'user',
            'content':
                'Mechanic: $userPreview\n\nAI Diagnostic Response: $aiPreview',
          },
        ],
        'max_tokens': 20,
        'temperature': 0.7,
      };

      final response = await http.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${EnvironmentConfig.openAIApiKey}',
        },
        body: json.encode(request),
      );

      if (response.statusCode != 200) {
        LokiService.instance.logOpenAIError(
          callType: 'session_title',
          sessionId: _sessionId ?? '',
          model: 'gpt-4o-mini',
          responseTimeMs: 0,
          errorCategory: response.statusCode == 429 ? 'rate_limit' : 'server_error',
          errorMessage: 'HTTP ${response.statusCode}',
          httpStatus: response.statusCode,
        );
      } else {
        final data = json.decode(response.body);
        String generatedTitle =
            data['choices'][0]['message']['content']?.trim() ?? '';

        // Remove quotes if AI wrapped title in quotes
        if (generatedTitle.startsWith('"') || generatedTitle.startsWith("'")) {
          generatedTitle = generatedTitle.substring(1);
        }
        if (generatedTitle.endsWith('"') || generatedTitle.endsWith("'")) {
          generatedTitle = generatedTitle.substring(
            0,
            generatedTitle.length - 1,
          );
        }

        // Add vehicle prefix if available (YEAR MAKE MODEL format)
        String finalTitle = generatedTitle;
        if (_decodedVehicle != null &&
            _decodedVehicle!.make != null &&
            _decodedVehicle!.model != null) {
          final vehicleString =
              '${_decodedVehicle!.year ?? ''} ${_decodedVehicle!.make} ${_decodedVehicle!.model}'
                  .trim();
          finalTitle = '$vehicleString: $generatedTitle';
        }

        if (mounted && finalTitle.isNotEmpty) {
          setState(() {
            _sessionTitle = finalTitle;
            _shouldAnimateTitle = true; // Animate the title change
          });

          // Update session in database with new title
          await _updateSessionTitle(finalTitle);
        }
      }
    } catch (e) {
      LokiService.instance.logOpenAIError(
        callType: 'session_title',
        sessionId: _sessionId ?? '',
        model: 'gpt-4o-mini',
        responseTimeMs: 0,
        errorCategory: 'network',
        errorMessage: e.toString(),
      );
      // Fallback to symptom-based title
      final fallbackTitle = _generateSessionTitle(
        vin: _capturedVIN ?? _decodedVehicle?.vin,
        symptoms: _messages.isNotEmpty && _messages.first.isUser
            ? _messages.first.text
            : null,
        status: SessionStatus.inProgress,
      );
      if (mounted) {
        setState(() {
          _sessionTitle = fallbackTitle;
        });
      }
    }
  }

  /// Update session title in database
  Future<void> _updateSessionTitle(String title) async {
    if (_sessionId == null) return;

    try {
      // Update in Supabase
      if (SupabaseService.isAvailable) {
        final sw = Stopwatch()..start();
        await SupabaseService.client
            .from('diagnostic_sessions')
            .update({
              'title': title,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', _sessionId!);
        sw.stop();
        LokiService.instance.logSupabaseSuccess(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: sw.elapsedMilliseconds);
      }

      // Update local database by re-saving the full session with new title
      // This triggers optimistic update in provider (doesn't reset state)
      await _createOrUpdateSession();
    } catch (e) {
      LokiService.instance.logSupabaseError(operation: 'update', table: 'diagnostic_sessions', responseTimeMs: 0, errorMessage: e.toString(), sessionId: _sessionId);
      // Silently handle error - title update is not critical
    }
  }

  /// Builds the welcome view for empty chat (ChatGPT-style)
  Widget _buildWelcomeView(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        constraints: BoxConstraints(
          minHeight:
              MediaQuery.of(context).size.height -
              MediaQuery.of(context).padding.top -
              kToolbarHeight,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Welcome heading
            Text(
              l10n.whatAreWeWorkingOn,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w500,
                color: AppTheme.charcoal,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 48),

            // Centered input field with rounded edges
            TextField(
              controller: _inputController,
              focusNode: _inputFocusNode,
              maxLines: 5,
              minLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _handleStart(),
              decoration: InputDecoration(
                hintText: l10n.describeYourCarProblem,
                hintStyle: const TextStyle(
                  color: AppTheme.mediumGray,
                  fontSize: 15,
                ),
                filled: true,
                fillColor: AppTheme.pureWhite,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppTheme.lightGray),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppTheme.lightGray),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: AppTheme.mychanicBlue,
                    width: 2,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                // Send button
                suffixIcon: _hasText
                    ? Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: AppTheme.mychanicBlue,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            onPressed: _handleStart,
                            icon: const Icon(
                              Icons.arrow_upward,
                              color: AppTheme.pureWhite,
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      )
                    : null,
              ),
            ),

            const SizedBox(height: 32),

            // Example prompts
            Text(
              l10n.examples,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.mediumGray,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 16),

            // Example prompt cards
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                _buildExamplePromptCard(l10n.carWontStart),
                _buildExamplePromptCard(l10n.checkEngineLightIsOn),
                _buildExamplePromptCard(l10n.strangeNoiseWhenBraking),
                _buildExamplePromptCard(l10n.airConditioningNotWorking),
              ],
            ),

            const SizedBox(height: 60), // Extra bottom padding
          ],
        ),
      ),
    );
  }

  /// Builds a tappable example prompt card
  Widget _buildExamplePromptCard(String text) {
    return InkWell(
      onTap: () {
        setState(() {
          _inputController.text = text;
        });
        _inputFocusNode.requestFocus();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.pureWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.lightGray, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 14, color: AppTheme.charcoal),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
    final currentShop = ref.watch(currentShopProvider);

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.home, color: Colors.white, size: 26),
                onPressed: () => context.go(AppRouter.home),
                tooltip: l10n.homeTooltip,
              ),
              IconButton(
                icon: const Icon(Icons.settings, color: Colors.white, size: 26),
                onPressed: () => _showSettingsMenu(context),
                tooltip: l10n.settingsTooltip,
              ),
            ],
          ),
        ),
        leadingWidth: 120,
        title: _shouldAnimateTitle
            ? TypingTextAnimation(
                text: _sessionTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                onComplete: () {
                  // After animation completes, disable animation flag
                  if (mounted) {
                    setState(() {
                      _shouldAnimateTitle = false;
                    });
                  }
                },
              )
            : StaticText(
                text: _sessionTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
        actions: [
          // Vehicle info button
          IconButton(
            icon: const Icon(
              Icons.directions_car,
              color: Colors.white,
              size: 28,
            ),
            onPressed: () => _showVehicleInfoDialog(),
            tooltip: l10n.vehicleInfoTooltip,
          ),
          // Session completion button (checkmark)
          IconButton(
            icon: const Icon(Icons.check, color: Colors.white, size: 30),
            onPressed: () => _showSessionCompletionReview(),
            tooltip: l10n.markSessionCompleteTooltip,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Chat messages area (expandable to fill space)
            Expanded(
              child: _isLoadingSession
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                  ? _buildWelcomeView(context) // Show welcome view for new chat
                  : ListView.builder(
                      controller: _scrollController,
                      reverse:
                          true, // Industry standard: messages flow from bottom up
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior
                          .onDrag, // WhatsApp-style: slide/scroll to dismiss keyboard
                      // Using default platform physics for native scroll behavior (elastic bounce on iOS)
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        top: 16,
                        bottom: 16,
                      ),
                      itemCount:
                          _messages.length + (_isLoadingMoreMessages ? 1 : 0),
                      itemBuilder: (context, index) {
                        // Show loading indicator at the end (when scrolling up to load older messages)
                        if (index == _messages.length &&
                            _isLoadingMoreMessages) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16.0),
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          );
                        }

                        // Reverse index: newest message (index 0) is at bottom
                        final reversedIndex = _messages.length - 1 - index;
                        final message = _messages[reversedIndex];
                        return _buildChatBubble(message);
                      },
                    ),
            ),

            // Bottom section - Input and buttons (scrollable when keyboard appears)
            // Hide when showing welcome view (messages are empty)
            if (_messages.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundGray,
                  border: Border(
                    top: BorderSide(
                      color: AppTheme.lightGray.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                        // Active steps dropdown (if any)
                        if (_activeSteps.isNotEmpty) ...[
                          Column(
                            children: [
                              // Show all steps when expanded, sorted by step number
                              if (_isStepsDropdownExpanded)
                                ...(() {
                                  // Sort steps by extracting step number (supports substeps like 3.1, 3.2)
                                  final sortedSteps = List<String>.from(
                                    _activeSteps,
                                  );
                                  sortedSteps.sort((a, b) {
                                    // Match patterns like "3." or "3.1"
                                    final aMatch = RegExp(
                                      r'^(\d+)(?:\.(\d+))?',
                                    ).firstMatch(a);
                                    final bMatch = RegExp(
                                      r'^(\d+)(?:\.(\d+))?',
                                    ).firstMatch(b);

                                    if (aMatch != null && bMatch != null) {
                                      final aMain = int.parse(aMatch.group(1)!);
                                      final bMain = int.parse(bMatch.group(1)!);

                                      // Compare main numbers first
                                      if (aMain != bMain) {
                                        return aMain.compareTo(bMain);
                                      }

                                      // If main numbers are equal, compare substep numbers
                                      final aSub = aMatch.group(2) != null
                                          ? int.parse(aMatch.group(2)!)
                                          : 0;
                                      final bSub = bMatch.group(2) != null
                                          ? int.parse(bMatch.group(2)!)
                                          : 0;
                                      return aSub.compareTo(bSub);
                                    }
                                    return 0;
                                  });

                                  return sortedSteps.map((step) {
                                    final cleanStep = step.replaceAll(
                                      RegExp(r'\*\*'),
                                      '',
                                    );
                                    final rating = _stepRatings[cleanStep];
                                    final isCurrentlyWorking =
                                        step == _activeSteps.last;
                                    // Check if this is a substep (e.g., "3.1")
                                    final isSubstep = RegExp(
                                      r'^\d+\.\d+\s',
                                    ).hasMatch(cleanStep);

                                    return GestureDetector(
                                      onTap: () {
                                        if (!isCurrentlyWorking) {
                                          setState(() {
                                            // Move this step to be the current "working on" step
                                            _activeSteps.remove(step);
                                            _activeSteps.add(step);
                                          });
                                          // Mark as working in database
                                          _markStepAsWorking(step);
                                        }
                                      },
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        margin: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isCurrentlyWorking
                                              ? AppTheme.mychanicBlue
                                                    .withOpacity(0.1)
                                              : AppTheme.pureWhite,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: isCurrentlyWorking
                                                ? AppTheme.mychanicBlue
                                                : AppTheme.mychanicBlue
                                                      .withOpacity(0.3),
                                            width: isCurrentlyWorking ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            // Indentation for substeps
                                            if (isSubstep)
                                              const SizedBox(width: 20),
                                            if (isCurrentlyWorking) ...[
                                              const Icon(
                                                Icons.play_circle_filled,
                                                size: 18,
                                                color: AppTheme.mychanicBlue,
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Expanded(
                                              child: Text(
                                                cleanStep,
                                                style: TextStyle(
                                                  fontSize: isSubstep ? 12 : 13,
                                                  color: isSubstep
                                                      ? AppTheme.charcoal
                                                            .withOpacity(0.85)
                                                      : AppTheme.charcoal,
                                                  fontWeight: isCurrentlyWorking
                                                      ? FontWeight.w600
                                                      : (isSubstep
                                                            ? FontWeight.normal
                                                            : FontWeight.w500),
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Helpful button
                                            GestureDetector(
                                              onTap: () async {
                                                final newRating =
                                                    rating == 'helpful'
                                                    ? null
                                                    : 'helpful';
                                                setState(() {
                                                  _stepRatings[cleanStep] =
                                                      newRating; // Use normalized text as key
                                                });
                                                await _saveStepRating(
                                                  step,
                                                  newRating,
                                                );

                                                // Show feedback toast only when rating is selected (not when cleared)
                                                if (newRating != null) {
                                                  Fluttertoast.cancel(); // Cancel any previous toast
                                                  Fluttertoast.showToast(
                                                    msg: "Marked as: Helpful",
                                                    toastLength:
                                                        Toast.LENGTH_SHORT,
                                                    gravity:
                                                        ToastGravity.BOTTOM,
                                                    timeInSecForIosWeb: 2,
                                                    backgroundColor:
                                                        Colors.green[600],
                                                    textColor: Colors.white,
                                                    fontSize: 14.0,
                                                  );
                                                }
                                              },
                                              child: Icon(
                                                Icons.check_circle,
                                                size: 22,
                                                color: rating == 'helpful'
                                                    ? Colors.green[600]
                                                    : AppTheme.mediumGray
                                                          .withOpacity(0.4),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Not helpful button
                                            GestureDetector(
                                              onTap: () async {
                                                final newRating =
                                                    rating == 'not_helpful'
                                                    ? null
                                                    : 'not_helpful';
                                                setState(() {
                                                  _stepRatings[cleanStep] =
                                                      newRating; // Use normalized text as key
                                                });
                                                await _saveStepRating(
                                                  step,
                                                  newRating,
                                                );

                                                // Show feedback toast only when rating is selected (not when cleared)
                                                if (newRating != null) {
                                                  Fluttertoast.cancel(); // Cancel any previous toast
                                                  Fluttertoast.showToast(
                                                    msg:
                                                        "Marked as: Not helpful",
                                                    toastLength:
                                                        Toast.LENGTH_SHORT,
                                                    gravity:
                                                        ToastGravity.BOTTOM,
                                                    timeInSecForIosWeb: 2,
                                                    backgroundColor:
                                                        Colors.red[600],
                                                    textColor: Colors.white,
                                                    fontSize: 14.0,
                                                  );
                                                }
                                              },
                                              child: Icon(
                                                Icons.close_rounded,
                                                size: 22,
                                                color: rating == 'not_helpful'
                                                    ? Colors.red[600]
                                                    : AppTheme.mediumGray
                                                          .withOpacity(0.4),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            // N/A button (orange thick button)
                                            GestureDetector(
                                              onTap: () async {
                                                final newRating =
                                                    rating == 'not_applicable'
                                                    ? null
                                                    : 'not_applicable';
                                                setState(() {
                                                  _stepRatings[cleanStep] =
                                                      newRating; // Use normalized text as key
                                                });
                                                await _saveStepRating(
                                                  step,
                                                  newRating,
                                                );

                                                // Show feedback toast only when rating is selected (not when cleared)
                                                if (newRating != null) {
                                                  Fluttertoast.cancel(); // Cancel any previous toast
                                                  Fluttertoast.showToast(
                                                    msg: "Marked as: N/A",
                                                    toastLength:
                                                        Toast.LENGTH_SHORT,
                                                    gravity:
                                                        ToastGravity.BOTTOM,
                                                    timeInSecForIosWeb: 2,
                                                    backgroundColor:
                                                        Colors.orange[600],
                                                    textColor: Colors.white,
                                                    fontSize: 14.0,
                                                  );
                                                }
                                              },
                                              child: Text(
                                                'N/A',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      rating == 'not_applicable'
                                                      ? Colors.orange[600]
                                                      : AppTheme.mediumGray
                                                            .withOpacity(0.4),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            GestureDetector(
                                              onTap: () async {
                                                setState(() {
                                                  _activeSteps.remove(step);
                                                  if (_activeSteps.isEmpty) {
                                                    _isStepsDropdownExpanded =
                                                        false;
                                                  }
                                                });
                                                // Update session to reflect removed step
                                                await _createOrUpdateSession();
                                              },
                                              child: const Icon(
                                                Icons.close,
                                                size: 26,
                                                color: AppTheme.mediumGray,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList();
                                })(),

                              // Current working step header (always visible)
                              GestureDetector(
                                onTap: _activeSteps.length > 1
                                    ? () {
                                        setState(() {
                                          _isStepsDropdownExpanded =
                                              !_isStepsDropdownExpanded;
                                        });
                                      }
                                    : null,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.mychanicBlue.withOpacity(
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppTheme.mychanicBlue,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        'Active Steps: ${_activeSteps.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.mychanicBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        '•',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.mychanicBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'Current Step:',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.mychanicBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _activeSteps.last.replaceAll(
                                            RegExp(r'\*\*'),
                                            '',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppTheme.charcoal,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (_activeSteps.length > 1)
                                        Icon(
                                          _isStepsDropdownExpanded
                                              ? Icons.keyboard_arrow_down
                                              : Icons.keyboard_arrow_up,
                                          size: 26,
                                          color: AppTheme.mychanicBlue,
                                        ),
                                      const SizedBox(width: 4),
                                      GestureDetector(
                                        onTap: () async {
                                          setState(() {
                                            _activeSteps.removeLast();
                                            if (_activeSteps.isEmpty) {
                                              _isStepsDropdownExpanded = false;
                                            }
                                          });
                                          // Update session to reflect removed step
                                          await _createOrUpdateSession();
                                        },
                                        child: const Icon(
                                          Icons.close,
                                          size: 26,
                                          color: AppTheme.mediumGray,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],

                        // VIN chip row - show captured VIN with delete option
                        if (_capturedVIN != null) ...[
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.pureWhite,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppTheme.mychanicBlue,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.directions_car,
                                        size: 26,
                                        color: AppTheme.mychanicBlue,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          _decodedVehicle != null
                                              ? '${_decodedVehicle!.year} ${_decodedVehicle!.make} ${_decodedVehicle!.model}'
                                              : _capturedVIN!,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: AppTheme.charcoal,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      GestureDetector(
                                        onTap: _clearVehicleInfo,
                                        child: const Icon(
                                          Icons.close,
                                          size: 20,
                                          color: AppTheme.mediumGray,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Show Resume button for completed sessions, input field for in-progress sessions
                        if (_isSessionCompleted)
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: ElevatedButton(
                              onPressed: _resumeSession,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.mychanicBlue,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                'Resume',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.pureWhite,
                                ),
                              ),
                            ),
                          )
                        else
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Image thumbnails preview (horizontally scrollable)
                              if (_selectedImages.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  height: 88,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _selectedImages.length,
                                    itemBuilder: (context, index) {
                                      return Container(
                                        margin: EdgeInsets.only(
                                          left: index == 0 ? 0 : 0,
                                          right: 8,
                                        ),
                                        child: Stack(
                                          children: [
                                            // Image thumbnail
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.file(
                                                _selectedImages[index],
                                                width: 80,
                                                height: 80,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            // Remove button (X)
                                            Positioned(
                                              top: 4,
                                              right: 4,
                                              child: GestureDetector(
                                                onTap: () =>
                                                    _removeImage(index),
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    4,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Colors.black54,
                                                        shape: BoxShape.circle,
                                                      ),
                                                  child: const Icon(
                                                    Icons.close,
                                                    size: 16,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),

                              // Input field with VIN scan button on the side
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  // VIN scan button (camera icon) - always show if no VIN captured yet
                                  if (_capturedVIN == null)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: 8.0,
                                      ),
                                      child: Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: AppTheme.mychanicBlue,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: IconButton(
                                          onPressed: _isLoading
                                              ? null
                                              : _handleScanCode,
                                          icon: const Icon(
                                            Icons.camera_alt,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                          tooltip: l10n.scanVinTooltip,
                                          padding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ),
                                  // Text input field with send button inside (ChatGPT style)
                                  Expanded(
                                    child: TextField(
                                      controller: _inputController,
                                      focusNode: _inputFocusNode,
                                      enabled:
                                          !_isLoading, // Disable while AI is responding
                                      maxLines: 5,
                                      minLines: 1,
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (_) => _handleStart(),
                                      decoration: InputDecoration(
                                        hintText: l10n.describeCarProblems,
                                        hintStyle: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: AppTheme.mediumGray,
                                            ),
                                        filled: true,
                                        fillColor: AppTheme.pureWhite,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppTheme.lightGray,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppTheme.lightGray,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppTheme.mychanicBlue,
                                            width: 2,
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.fromLTRB(
                                              50,
                                              12,
                                              50,
                                              12,
                                            ),
                                        // Attachment button (plus icon like ChatGPT) on the left
                                        prefixIcon: !_isLoading
                                            ? IconButton(
                                                onPressed:
                                                    _showImagePickerOptions,
                                                icon: const Icon(
                                                  Icons.add_circle_outline,
                                                  color: AppTheme.mediumGray,
                                                  size: 26,
                                                ),
                                              )
                                            : null,
                                        // Send button inside the text field (only show when text exists OR images selected AND not loading)
                                        suffixIcon:
                                            (_hasText ||
                                                    _selectedImages
                                                        .isNotEmpty) &&
                                                !_isLoading
                                            ? Padding(
                                                padding: const EdgeInsets.all(
                                                  8.0,
                                                ),
                                                child: Container(
                                                  width: 32,
                                                  height: 32,
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: AppTheme
                                                            .mychanicBlue,
                                                        shape: BoxShape.circle,
                                                      ),
                                                  child: IconButton(
                                                    onPressed: _handleStart,
                                                    icon: const Icon(
                                                      Icons.arrow_upward,
                                                      color: AppTheme.pureWhite,
                                                      size: 26,
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                    iconSize: 20,
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _IOSMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  const _IOSMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? Colors.red : AppTheme.charcoal;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    color: color,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Colors.grey.withOpacity(0.3),
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen image viewer with swipe navigation
class _FullScreenImageViewer extends StatefulWidget {
  final String initialUrl;
  final List<String> imageUrls;

  const _FullScreenImageViewer({
    required this.initialUrl,
    required this.imageUrls,
  });

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.imageUrls.indexOf(widget.initialUrl);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
          onPressed: () => Navigator.pop(context),
        ),
        title: widget.imageUrls.length > 1
            ? Text(
                '${_currentIndex + 1} / ${widget.imageUrls.length}',
                style: const TextStyle(color: Colors.white),
              )
            : null,
      ),
      body: PageView.builder(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemCount: widget.imageUrls.length,
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                widget.imageUrls[index],
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(Icons.error, color: Colors.white, size: 48),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Simple chat message model
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String>? imageUrls;
  final String?
  imageAnalysis; // RAG: AI's analysis of the image(s) for context caching

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.imageUrls,
    this.imageAnalysis,
  });

  bool get hasImages => imageUrls != null && imageUrls!.isNotEmpty;

  // RAG: copyWith method for updating messages with analysis
  ChatMessage copyWith({
    String? text,
    bool? isUser,
    DateTime? timestamp,
    List<String>? imageUrls,
    String? imageAnalysis,
  }) {
    return ChatMessage(
      text: text ?? this.text,
      isUser: isUser ?? this.isUser,
      timestamp: timestamp ?? this.timestamp,
      imageUrls: imageUrls ?? this.imageUrls,
      imageAnalysis: imageAnalysis ?? this.imageAnalysis,
    );
  }
}
