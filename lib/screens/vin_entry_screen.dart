import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/vin_provider.dart';
import '../utils/app_router.dart';
import '../utils/app_theme.dart';
import '../utils/vin_validator.dart';
import '../models/vehicle.dart';
import '../widgets/vin_camera_picker.dart';

class VinEntryScreen extends ConsumerStatefulWidget {
  const VinEntryScreen({super.key});

  @override
  ConsumerState<VinEntryScreen> createState() => _VinEntryScreenState();
}

class _VinEntryScreenState extends ConsumerState<VinEntryScreen> {
  final TextEditingController _vinController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _makeController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final FocusNode _vinFocusNode = FocusNode();

  bool _showManualEntry = false;

  @override
  void initState() {
    super.initState();
    _vinController.addListener(_onVinChanged);
  }

  @override
  void dispose() {
    _vinController.dispose();
    _yearController.dispose();
    _makeController.dispose();
    _modelController.dispose();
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
          // Trigger VIN decoding
          ref.read(vinStateProvider.notifier).updateVin(vin);
        },
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _toggleManualEntry() {
    setState(() {
      _showManualEntry = !_showManualEntry;
    });

    if (_showManualEntry) {
      // Clear any previous decoded vehicle
      ref.read(vinStateProvider.notifier).clearManualEntry();
    }
  }

  void _saveManualVehicle() {
    final year = _yearController.text.trim();
    final make = _makeController.text.trim();
    final model = _modelController.text.trim();

    if (year != '' && make.isNotEmpty && model.isNotEmpty) {
      final vehicle = Vehicle(
        vin: VinValidator.cleanVin(_vinController.text),
        year: year != null ? int.tryParse(year) : null,
        make: make,
        model: model,
      );

      ref.read(vinStateProvider.notifier).setManualVehicle(vehicle);
    }
  }

  void _proceedToNext() {
    final vinState = ref.read(vinStateProvider);

    if (vinState.canProceed) {
      context.push(AppRouter.dtcEntry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final vinState = ref.watch(vinStateProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.vehicleInformationTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: _showManualEntry ? null : _toggleManualEntry,
            child: Text(l10n.manualEntryLabel),
          ),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Text(
              'Enter Vehicle Details',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Start by entering the VIN to automatically identify the vehicle',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.mediumGray,
              ),
            ),
            const SizedBox(height: 32),

            // VIN Input Section
            _buildVinInputSection(vinState, theme),

            const SizedBox(height: 24),

            // Vehicle Info Display
            if (vinState.currentVehicle != null)
              _buildVehicleInfoCard(vinState.currentVehicle!, theme),

            // Manual Entry Section
            if (_showManualEntry) ...[
              const SizedBox(height: 24),
              _buildManualEntrySection(theme),
            ],

            const SizedBox(height: 32),

            // Continue Button
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: vinState.canProceed ? _proceedToNext : null,
                    child: Text(l10n.continueButton),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // Skip Option
            Center(
              child: TextButton(
                onPressed: _toggleManualEntry,
                child: Text(
                  _showManualEntry
                      ? 'Try VIN Entry'
                      : 'Manually Enter Vehicle Information',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVinInputSection(VinState vinState, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.camera_alt, color: AppTheme.techBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Vehicle Identification Number (VIN)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // VIN Input Field
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return TextFormField(
                  controller: _vinController,
                  focusNode: _vinFocusNode,
                  decoration: InputDecoration(
                    hintText: l10n.enter17CharacterVin,
                    prefixIcon: const Icon(Icons.directions_car),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Camera scan button
                        IconButton(
                          onPressed: _showVinScanner,
                          icon: const Icon(Icons.camera_alt),
                          tooltip: l10n.scanVinTooltip,
                        ),
                        // Status indicator
                        if (vinState.isDecoding)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: Padding(
                              padding: EdgeInsets.all(12.0),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else if (vinState.validation.isValid &&
                            vinState.cleanVin.length == 17)
                          const Padding(
                            padding: EdgeInsets.only(right: 12.0),
                            child: Icon(
                              Icons.check_circle,
                              color: AppTheme.successGreen,
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                      ],
                    ),
                    errorText: vinState.validation.error,
                    counterText: '${vinState.cleanVin.length}/17',
                  ),
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(17),
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[A-HJ-NPR-Z0-9]'),
                    ),
                    _VinInputFormatter(),
                  ],
                  textCapitalization: TextCapitalization.characters,
                  onFieldSubmitted: (_) {
                    if (vinState.validation.isValid &&
                        vinState.cleanVin.length == 17) {
                      _proceedToNext();
                    }
                  },
                );
              },
            ),

            // VIN Status
            const SizedBox(height: 12),
            _buildVinStatus(vinState, theme),

            // Decode Error
            if (vinState.decodeError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.errorRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning,
                      color: AppTheme.errorRed,
                      size: 26,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        vinState.decodeError!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.errorRed,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVinStatus(VinState vinState, ThemeData theme) {
    if (vinState.cleanVin.isEmpty) {
      return const SizedBox.shrink();
    }

    Color statusColor = AppTheme.mediumGray;
    IconData statusIcon = Icons.info;
    String statusText = 'Enter VIN...';

    if (vinState.validation.isValid) {
      if (vinState.cleanVin.length == 17) {
        if (vinState.isDecoding) {
          statusColor = AppTheme.techBlue;
          statusIcon = Icons.search;
          statusText = 'Looking up vehicle information...';
        } else if (vinState.currentVehicle != null) {
          statusColor = AppTheme.successGreen;
          statusIcon = Icons.check_circle;
          statusText = 'Vehicle identified successfully';
        } else {
          statusColor = AppTheme.warningOrange;
          statusIcon = Icons.warning;
          statusText = 'Unable to identify vehicle - try manual entry';
        }
      } else {
        statusColor = AppTheme.techBlue;
        statusIcon = Icons.edit;
        statusText = 'Continue typing VIN...';
      }
    } else {
      statusColor = AppTheme.errorRed;
      statusIcon = Icons.error;
      statusText = vinState.validation.error ?? 'Invalid VIN format';
    }

    return Row(
      children: [
        Icon(statusIcon, color: statusColor, size: 26),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            statusText,
            style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleInfoCard(Vehicle vehicle, ThemeData theme) {
    return Card(
      color: AppTheme.successGreen.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle, color: AppTheme.successGreen),
                const SizedBox(width: 12),
                Text(
                  'Vehicle Identified',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppTheme.successGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Vehicle Details
            _buildInfoRow(
              'Year:',
              vehicle.year?.toString() ?? 'Unknown',
              theme,
            ),
            _buildInfoRow('Make:', vehicle.make ?? 'Unknown', theme),
            _buildInfoRow('Model:', vehicle.model ?? 'Unknown', theme),
            if (vehicle.engine != null)
              _buildInfoRow('Engine:', vehicle.engine!, theme),
            if (vehicle.vin != null)
              _buildInfoRow(
                'VIN:',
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: AppTheme.mediumGray,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualEntrySection(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.edit, color: AppTheme.techBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Manual Vehicle Entry',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Year Field
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return TextFormField(
                  controller: _yearController,
                  decoration: InputDecoration(
                    labelText: l10n.year,
                    hintText: l10n.year2020Hint,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  onChanged: (_) => _saveManualVehicle(),
                );
              },
            ),
            const SizedBox(height: 16),

            // Make Field
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return TextFormField(
                  controller: _makeController,
                  decoration: InputDecoration(
                    labelText: l10n.make,
                    hintText: l10n.toyotaHint,
                  ),
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => _saveManualVehicle(),
                );
              },
            ),
            const SizedBox(height: 16),

            // Model Field
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return TextFormField(
                  controller: _modelController,
                  decoration: InputDecoration(
                    labelText: l10n.model,
                    hintText: l10n.camryHint,
                  ),
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => _saveManualVehicle(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom formatter for VIN input
class _VinInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Convert to uppercase and remove invalid characters
    final cleanText = newValue.text.toUpperCase().replaceAll(
      RegExp(r'[^A-HJ-NPR-Z0-9]'),
      '',
    );

    // Preserve the cursor position
    // Calculate how many characters were removed before the cursor
    int selectionIndex = newValue.selection.end;
    final originalTextBeforeCursor = newValue.text.substring(0, selectionIndex);
    final cleanedTextBeforeCursor = originalTextBeforeCursor
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-HJ-NPR-Z0-9]'), '');

    // The new cursor position should be at the end of the cleaned text before cursor
    final newOffset = cleanedTextBeforeCursor.length;

    return TextEditingValue(
      text: cleanText,
      selection: TextSelection.collapsed(
        offset: newOffset.clamp(0, cleanText.length),
      ),
    );
  }
}
