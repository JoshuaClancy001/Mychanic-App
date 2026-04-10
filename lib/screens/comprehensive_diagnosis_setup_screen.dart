import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/vin_provider.dart';
import '../utils/app_theme.dart';
import '../utils/vin_validator.dart';
import '../utils/dtc_validator.dart';
import '../models/vehicle.dart';
import '../widgets/vin_camera_picker.dart';
import 'interactive_diagnostic_sessions/select_diagnostic_version_screen.dart';

class ComprehensiveDiagnosisSetupScreen extends ConsumerStatefulWidget {
  const ComprehensiveDiagnosisSetupScreen({super.key});

  @override
  ConsumerState<ComprehensiveDiagnosisSetupScreen> createState() =>
      _ComprehensiveDiagnosisSetupScreenState();
}

class _ComprehensiveDiagnosisSetupScreenState
    extends ConsumerState<ComprehensiveDiagnosisSetupScreen> {
  final TextEditingController _vinController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _makeController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _dtcInputController = TextEditingController();
  final TextEditingController _symptomsController = TextEditingController();
  final FocusNode _vinFocusNode = FocusNode();

  bool _showManualVinEntry = false;
  bool _noDtcCodesFound = false;
  List<String> _addedDtcCodes = [];

  @override
  void initState() {
    super.initState();
    _vinController.addListener(_onVinChanged);
    // Reset VIN state so previous session data doesn't carry over
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(vinStateProvider.notifier).reset();
    });

    // Open VIN scanner automatically on first load — delay to let route animation finish
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _showVinScanner();
    });
  }

  @override
  void dispose() {
    _vinController.dispose();
    _yearController.dispose();
    _makeController.dispose();
    _modelController.dispose();
    _dtcInputController.dispose();
    _symptomsController.dispose();
    _vinFocusNode.dispose();
    super.dispose();
  }

  void _onVinChanged() {
    ref.read(vinStateProvider.notifier).updateVin(_vinController.text);
  }

  void _showVinScanner() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => VinCameraPicker(
        onVinCaptured: (vin) {
          Navigator.of(context).pop();
          _vinController.text = vin;
          ref.read(vinStateProvider.notifier).updateVin(vin);
        },
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _toggleManualVinEntry() {
    setState(() {
      _showManualVinEntry = !_showManualVinEntry;
    });

    if (_showManualVinEntry) {
      ref.read(vinStateProvider.notifier).clearManualEntry();
    }
  }

  void _saveManualVehicle() {
    final year = int.tryParse(_yearController.text);
    final make = _makeController.text.trim();
    final model = _modelController.text.trim();

    if (year != null && make.isNotEmpty && model.isNotEmpty) {
      final vehicle = Vehicle(
        vin: VinValidator.cleanVin(_vinController.text),
        year: year,
        make: make,
        model: model,
      );

      ref.read(vinStateProvider.notifier).setManualVehicle(vehicle);
    }
  }

  void _addDtcCode() {
    final l10n = AppLocalizations.of(context)!;
    final dtcInput = _dtcInputController.text.trim().toUpperCase();

    if (dtcInput.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.pleaseEnterDtcCode)));
      return;
    }

    // Validate DTC format
    final validation = DtcValidator.validateDtcInput(dtcInput);
    if (!validation.isValid || validation.validCodes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validation.error ?? l10n.invalidDtcCode)),
      );
      return;
    }

    final dtcCode = validation.validCodes.first;

    if (_addedDtcCodes.contains(dtcCode)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.dtcCodeAlreadyAdded)));
      return;
    }

    setState(() {
      _addedDtcCodes.add(dtcCode);
    });

    _dtcInputController.clear();
  }

  void _removeDtcCode(String dtcCode) {
    setState(() {
      _addedDtcCodes.remove(dtcCode);
    });
  }

  void _proceedToProblemDescription() {
    final l10n = AppLocalizations.of(context)!;
    final vinState = ref.read(vinStateProvider);

    if (vinState.currentVehicle == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pleaseEnterVehicleInformation)),
      );
      return;
    }

    if (_addedDtcCodes.isEmpty && !_noDtcCodesFound) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.pleaseAddAtLeastOneDtcCode)));
      return;
    }

    if (_symptomsController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.pleaseDescribeTheSymptoms)));
      return;
    }

    final vehicle = vinState.currentVehicle!;
    final symptoms = _symptomsController.text.trim();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SelectDiagnosticVersionScreen(
          vehicle: vehicle,
          dtcCodes: _addedDtcCodes,
          symptoms: symptoms,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final vinState = ref.watch(vinStateProvider);
    final theme = Theme.of(context);

    // Check if VIN is complete
    final isVinComplete = vinState.currentVehicle != null;

    return WillPopScope(
      onWillPop: () async {
        // Allow back navigation
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.vehicleDiagnosis),
          backgroundColor: AppTheme.mychanicBlue,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/home');
              }
            },
          ),
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
          padding: const EdgeInsets.all(20.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height - 160,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Text(
                  l10n.whatAreWeWorkingOn,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.setupScreenSubtitle,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),

                // Step 1: VIN Entry Section
                _buildStepHeader(
                  theme,
                  stepNumber: 1,
                  title: l10n.vehicleInformation,
                  isComplete: isVinComplete,
                ),
                const SizedBox(height: 16),
                _buildVinEntrySection(vinState, theme, l10n),
                const SizedBox(height: 32),

                // Step 2: DTC Entry Section (only visible if VIN is complete)
                if (isVinComplete) ...[
                  _buildStepHeader(
                    theme,
                    stepNumber: 2,
                    title: l10n.diagnosticTroubleCodesLabel,
                    isComplete: _addedDtcCodes.isNotEmpty || _noDtcCodesFound,
                  ),
                  const SizedBox(height: 16),
                  _buildDtcEntrySection(theme, l10n),
                  const SizedBox(height: 32),
                ],

                // Step 3: Symptoms Section (only visible if DTC codes are added or none found)
                if (isVinComplete && (_addedDtcCodes.isNotEmpty || _noDtcCodesFound)) ...[
                  _buildStepHeader(
                    theme,
                    stepNumber: 3,
                    title: l10n.symptomsDescription,
                    isComplete: _symptomsController.text.trim().isNotEmpty,
                  ),
                  const SizedBox(height: 16),
                  _buildSymptomsSection(theme, l10n),
                  const SizedBox(height: 32),
                ],

                // Step 4: Summary and Proceed Button (only visible if all are complete)
                if (isVinComplete &&
                    (_addedDtcCodes.isNotEmpty || _noDtcCodesFound) &&
                    _symptomsController.text.trim().isNotEmpty) ...[
                  _buildStepHeader(
                    theme,
                    stepNumber: 4,
                    title: l10n.readyToDiagnose,
                    isComplete: true,
                  ),
                  const SizedBox(height: 16),
                  _buildSummaryCard(theme, l10n, vinState),
                  const SizedBox(height: 24),
                ],

                // Action Buttons
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                        (isVinComplete &&
                            (_addedDtcCodes.isNotEmpty || _noDtcCodesFound) &&
                            _symptomsController.text.trim().isNotEmpty)
                        ? _proceedToProblemDescription
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.mychanicBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      l10n.doneEnteringCarInfo,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => context.pop(),
                    style: TextButton.styleFrom(
                      backgroundColor: AppTheme.lightGray.withValues(
                        alpha: 0.5,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      l10n.cancel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppTheme.charcoal,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepHeader(
    ThemeData theme, {
    required int stepNumber,
    required String title,
    required bool isComplete,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isComplete ? AppTheme.successGreen : AppTheme.mychanicBlue,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Center(
            child: isComplete
                ? const Icon(Icons.check, color: Colors.white, size: 20)
                : Text(
                    '$stepNumber',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
      ],
    );
  }

  Widget _buildVinEntrySection(
    VinState vinState,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // VIN Input
            if (!_showManualVinEntry) ...[
              Row(
                children: [
                  const Icon(Icons.camera_alt, color: AppTheme.mychanicBlue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.scanOrEnterVin,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _vinController,
                focusNode: _vinFocusNode,
                decoration: InputDecoration(
                  hintText: l10n.enter17CharacterVin,
                  prefixIcon: const Icon(Icons.directions_car),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: _showVinScanner,
                        icon: const Icon(
                          Icons.camera_alt,
                          color: AppTheme.mychanicBlue,
                        ),
                        tooltip: l10n.scanVinWithCamera,
                      ),
                      if (vinState.validation.isValid &&
                          vinState.cleanVin.length == 17)
                        Padding(
                          padding: const EdgeInsets.only(right: 12.0),
                          child: Icon(
                            Icons.check_circle,
                            color: AppTheme.successGreen,
                          ),
                        ),
                    ],
                  ),
                  errorText: vinState.validation.error,
                  counterText: '${vinState.cleanVin.length}/17',
                ),
                inputFormatters: [
                  LengthLimitingTextInputFormatter(17),
                  FilteringTextInputFormatter.allow(RegExp(r'[A-HJ-NPR-Z0-9]')),
                ],
                textCapitalization: TextCapitalization.characters,
              ),
              const SizedBox(height: 12),
              _buildVinStatus(vinState, theme, l10n),
            ],

            // Vehicle Info Display
            if (vinState.currentVehicle != null) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              _buildVehicleInfoCard(vinState.currentVehicle!, theme, l10n),
            ],

            // Manual Entry Option
            if (!_showManualVinEntry && vinState.currentVehicle != null) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: _toggleManualVinEntry,
                child: Text(l10n.editVehicleInformation),
              ),
            ],

            // Manual Entry Section
            if (_showManualVinEntry) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              _buildManualEntrySection(theme, l10n),
            ],

            // Toggle Manual Entry
            if (!_showManualVinEntry && vinState.currentVehicle == null) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: _toggleManualVinEntry,
                child: Text(l10n.manuallyEnterVehicleInfo),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVinStatus(
    VinState vinState,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    if (vinState.cleanVin.isEmpty) {
      return const SizedBox.shrink();
    }

    Color statusColor = AppTheme.mediumGray;
    IconData statusIcon = Icons.info;
    String statusText = l10n.enter17CharacterVin;

    if (vinState.validation.isValid) {
      if (vinState.cleanVin.length == 17) {
        if (vinState.isDecoding) {
          statusColor = AppTheme.techBlue;
          statusIcon = Icons.search;
          statusText = l10n.lookingUpVehicleInfo;
        } else if (vinState.currentVehicle != null) {
          statusColor = AppTheme.successGreen;
          statusIcon = Icons.check_circle;
          statusText = l10n.vehicleIdentifiedSuccessfully;
        } else {
          statusColor = AppTheme.warningOrange;
          statusIcon = Icons.warning;
          statusText = l10n.unableToIdentifyVehicle;
        }
      } else {
        statusColor = AppTheme.techBlue;
        statusIcon = Icons.edit;
        statusText = l10n.continueTypingVin;
      }
    } else {
      statusColor = AppTheme.errorRed;
      statusIcon = Icons.error;
      statusText = vinState.validation.error ?? l10n.invalidVinFormat;
    }

    return Row(
      children: [
        Icon(statusIcon, color: statusColor, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            statusText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: statusColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleInfoCard(
    Vehicle vehicle,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return Card(
      color: AppTheme.successGreen.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: AppTheme.successGreen,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.vehicleIdentified,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.successGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              '${l10n.year}:',
              vehicle.year?.toString() ?? l10n.unknown,
              theme,
            ),
            _buildInfoRow('${l10n.make}:', vehicle.make ?? l10n.unknown, theme),
            _buildInfoRow(
              '${l10n.model}:',
              vehicle.model ?? l10n.unknown,
              theme,
            ),
            if (vehicle.engine != null)
              _buildInfoRow('${l10n.engine}:', vehicle.engine!, theme),
            if (vehicle.vin != null)
              _buildInfoRow(
                '${l10n.vin}:',
                VinValidator.formatVin(vehicle.vin!),
                theme,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Flexible(
            child: Text(
              value,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualEntrySection(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.manuallyEnterVehicleInfo, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        TextFormField(
          controller: _yearController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: InputDecoration(labelText: l10n.year, hintText: '2020'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _makeController,
          decoration: InputDecoration(
            labelText: l10n.make,
            hintText: 'Honda, Toyota, Ford',
          ),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _modelController,
          decoration: InputDecoration(
            labelText: l10n.model,
            hintText: 'Civic, Accord',
          ),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saveManualVehicle,
            child: Text(l10n.save),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: _toggleManualVinEntry,
            child: Text(l10n.backToVinScan),
          ),
        ),
      ],
    );
  }

  Widget _buildDtcEntrySection(ThemeData theme, AppLocalizations l10n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.list_alt, color: AppTheme.mychanicBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.addDtcCodesOneByOne,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.enterEachDtcIndividually,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            // DTC Input Field
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _dtcInputController,
                    decoration: InputDecoration(
                      labelText: l10n.dtcCodeLabel,
                      hintText: 'P0301',
                      prefixIcon: const Icon(Icons.code),
                      counterText: '${_dtcInputController.text.length}/5',
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[PCBUpcbu0-9]')),
                      LengthLimitingTextInputFormatter(5),
                      UpperCaseTextFormatter(),
                    ],
                    onFieldSubmitted: (_) => _addDtcCode(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _addDtcCode,
                  icon: const Icon(Icons.add_circle),
                  tooltip: l10n.addDtcCode,
                  iconSize: 28,
                ),
              ],
            ),

            // Quick DTC Examples
            const SizedBox(height: 16),
            Text(l10n.quickAdd, style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickDtcButton('P0301', theme),
                _buildQuickDtcButton('P0420', theme),
                _buildQuickDtcButton('P0171', theme),
                _buildQuickDtcButton('B0001', theme),
              ],
            ),

            // No DTC codes option
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                setState(() {
                  _noDtcCodesFound = !_noDtcCodesFound;
                  if (_noDtcCodesFound) _addedDtcCodes.clear();
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  children: [
                    Checkbox(
                      value: _noDtcCodesFound,
                      onChanged: (value) {
                        setState(() {
                          _noDtcCodesFound = value ?? false;
                          if (_noDtcCodesFound) _addedDtcCodes.clear();
                        });
                      },
                      activeColor: AppTheme.mychanicBlue,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.noDtcCodesFound,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            l10n.noDtcCodesFoundDescription,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.charcoal.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Added DTC Codes Display
            if (_addedDtcCodes.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              Text(
                '${l10n.addedCodes} (${_addedDtcCodes.length})',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _addedDtcCodes.map((dtc) {
                  final description = DtcValidator.getDtcDescription(dtc);
                  return _buildAddedDtcChip(dtc, description, theme);
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSymptomsSection(ThemeData theme, AppLocalizations l10n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.description, color: AppTheme.mychanicBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.describeSymptomsHeader,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.whatSymptomsExperiencing,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            // Symptoms Input Field
            TextFormField(
              controller: _symptomsController,
              decoration: InputDecoration(
                labelText: l10n.symptomsLabel,
                hintText: l10n.symptomsHint,
                prefixIcon: const Icon(Icons.info),
                border: const OutlineInputBorder(),
              ),
              maxLines: 4,
              maxLength: 500,
              onChanged: (_) =>
                  setState(() {}), // Rebuild to update step completion
            ),

            // Quick Symptom Examples
            const SizedBox(height: 16),
            Text(l10n.quickAdd, style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickSymptomButton(l10n.symptomEngineRoughIdle, theme),
                _buildQuickSymptomButton(l10n.symptomCheckEngineLight, theme),
                _buildQuickSymptomButton(l10n.symptomPoorAcceleration, theme),
                _buildQuickSymptomButton(l10n.symptomHardStarting, theme),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickSymptomButton(String symptom, ThemeData theme) {
    return OutlinedButton.icon(
      onPressed: () {
        final currentSymptoms = _symptomsController.text.trim();
        if (currentSymptoms.isEmpty) {
          _symptomsController.text = symptom;
        } else {
          _symptomsController.text = '$currentSymptoms, $symptom';
        }
        setState(() {}); // Rebuild to update step completion
      },
      icon: const Icon(Icons.add, size: 14),
      label: Text(symptom),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        iconColor: AppTheme.mychanicBlue,
        side: const BorderSide(color: AppTheme.mychanicBlue),
      ),
    );
  }

  Widget _buildQuickDtcButton(String dtc, ThemeData theme) {
    return OutlinedButton.icon(
      onPressed: () {
        _dtcInputController.text = dtc;
        _addDtcCode();
      },
      icon: const Icon(Icons.add, size: 14),
      label: Text(dtc),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        iconColor: AppTheme.mychanicBlue,
        side: const BorderSide(color: AppTheme.mychanicBlue),
      ),
    );
  }

  Widget _buildAddedDtcChip(String dtc, String? description, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.mychanicBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.mychanicBlue.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dtc,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: AppTheme.mychanicBlue,
                  ),
                ),
                if (description != null)
                  Text(
                    description,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: AppTheme.charcoal.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _removeDtcCode(dtc),
            child: const Icon(
              Icons.close,
              size: 16,
              color: AppTheme.mychanicBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    ThemeData theme,
    AppLocalizations l10n,
    VinState vinState,
  ) {
    return Card(
      color: AppTheme.successGreen.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle, color: AppTheme.successGreen),
                const SizedBox(width: 12),
                Text(
                  l10n.readyToDiagnose,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.successGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSummaryRow(
              '${l10n.vehicle}:',
              '${vinState.currentVehicle?.year} ${vinState.currentVehicle?.make} ${vinState.currentVehicle?.model}',
              theme,
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              '${l10n.dtcCodesLabel}:',
              _noDtcCodesFound
                  ? l10n.noDtcCodesFound
                  : l10n.codesAddedCount(_addedDtcCodes.length),
              theme,
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              '${l10n.symptoms}:',
              _symptomsController.text.isEmpty
                  ? l10n.notYetDescribed
                  : '${_symptomsController.text.length} ${l10n.characters}',
              theme,
            ),
            const SizedBox(height: 8),
            _buildSummaryRow('${l10n.nextStep}:', l10n.getAiDiagnosis, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
