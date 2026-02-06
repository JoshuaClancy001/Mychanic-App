import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/dtc_provider.dart';
import '../providers/vin_provider.dart';
import '../utils/dtc_validator.dart';

class DtcEntryScreen extends ConsumerWidget {
  const DtcEntryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dtcState = ref.watch(dtcStateProvider);
    final vinState = ref.watch(vinStateProvider);
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.vehicleDiagnosis),
        backgroundColor: theme.colorScheme.surface,
        foregroundColor: theme.colorScheme.onSurface,
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Vehicle Summary Card
            if (vinState.currentVehicle != null) ...[
              _VehicleSummaryCard(vehicle: vinState.currentVehicle!),
              const SizedBox(height: 24),
            ],

            // DTC Input Section
            _DtcInputSection(),
            const SizedBox(height: 24),

            // DTC Results Display
            if (dtcState.parseResults.isNotEmpty) ...[
              _DtcResultsSection(),
              const SizedBox(height: 24),
            ],

            // Symptoms Input Section
            _SymptomsInputSection(),
            const SizedBox(height: 32),

            // Action Buttons
            _ActionButtons(),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _VehicleSummaryCard extends StatelessWidget {
  final dynamic vehicle; // Vehicle model

  const _VehicleSummaryCard({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.directions_car,
                  color: theme.colorScheme.primary,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Text(
                  'Vehicle Information',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${vehicle.year} ${vehicle.make} ${vehicle.model}',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            if (vehicle.vin != null) ...[
              const SizedBox(height: 4),
              Text(
                'VIN: ${vehicle.vin}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DtcInputSection extends ConsumerStatefulWidget {
  @override
  ConsumerState<_DtcInputSection> createState() => _DtcInputSectionState();
}

class _DtcInputSectionState extends ConsumerState<_DtcInputSection> {
  late TextEditingController _dtcController;

  @override
  void initState() {
    super.initState();
    _dtcController = TextEditingController();
  }

  @override
  void dispose() {
    _dtcController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dtcState = ref.watch(dtcStateProvider);
    final dtcNotifier = ref.read(dtcStateProvider.notifier);
    final theme = Theme.of(context);

    // Update controller text when state changes
    if (_dtcController.text != dtcState.dtcInput) {
      _dtcController.text = dtcState.dtcInput;
      _dtcController.selection = TextSelection.fromPosition(
        TextPosition(offset: _dtcController.text.length),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Diagnostic Trouble Codes (DTC)',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Enter the DTC codes shown on your scanner, separated by commas',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 16),
        
        TextFormField(
          controller: _dtcController,
          onChanged: dtcNotifier.updateDtcInput,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9,\s]')),
            UpperCaseTextFormatter(),
          ],
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context)!.dtcCodesLabel,
            hintText: AppLocalizations.of(context)!.dtcCodesHint,
            helperText: 'Format: Letter + 4 digits (P0301, B0001, etc.)',
            errorText: dtcState.validation.error,
            suffixIcon: dtcState.dtcInput.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => dtcNotifier.updateDtcInput(''),
                  )
                : null,
          ),
          maxLines: 2,
        ),
        
        // Quick Examples
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _QuickDtcChip('P0301', dtcNotifier),
            _QuickDtcChip('P0420', dtcNotifier),
            _QuickDtcChip('P0171', dtcNotifier),
            _QuickDtcChip('B0001', dtcNotifier),
            _QuickDtcChip('C1200', dtcNotifier),
          ],
        ),
      ],
    );
  }
}

class _QuickDtcChip extends StatelessWidget {
  final String dtc;
  final DtcStateNotifier notifier;

  const _QuickDtcChip(this.dtc, this.notifier);

  @override
  Widget build(BuildContext context) {
    final description = DtcValidator.getDtcDescription(dtc);
    
    return ActionChip(
      label: Text(dtc),
      tooltip: description ?? DtcValidator.getDtcCategory(dtc),
      onPressed: () => notifier.addSuggestedDtc(dtc),
    );
  }
}

class _DtcResultsSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dtcState = ref.watch(dtcStateProvider);
    final dtcNotifier = ref.read(dtcStateProvider.notifier);
    final theme = Theme.of(context);
    
    if (dtcState.parseResults.isEmpty) return const SizedBox.shrink();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DTC Analysis',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        
        ...dtcState.parseResults.map((result) => 
          _DtcResultCard(result: result, onRemove: dtcNotifier.removeDtc)
        ),
        
        // Validation Summary
        if (dtcState.hasValidDtcs || dtcState.hasInvalidDtcs) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dtcState.hasInvalidDtcs 
                  ? theme.colorScheme.errorContainer.withValues(alpha: 0.1)
                  : theme.colorScheme.primaryContainer.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: dtcState.hasInvalidDtcs 
                    ? theme.colorScheme.error.withValues(alpha: 0.3)
                    : theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  dtcState.hasInvalidDtcs ? Icons.warning : Icons.check_circle,
                  color: dtcState.hasInvalidDtcs 
                      ? theme.colorScheme.error 
                      : theme.colorScheme.primary,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dtcState.validation.summary,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: dtcState.hasInvalidDtcs 
                          ? theme.colorScheme.error 
                          : theme.colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DtcResultCard extends StatelessWidget {
  final DtcParseResult result;
  final Function(String) onRemove;

  const _DtcResultCard({
    required this.result,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Status Icon
            Icon(
              result.isValid ? Icons.check_circle : Icons.error,
              color: result.isValid 
                  ? theme.colorScheme.primary 
                  : theme.colorScheme.error,
              size: 26,
            ),
            const SizedBox(width: 12),
            
            // DTC Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.code,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: result.isValid 
                          ? null 
                          : theme.colorScheme.error,
                    ),
                  ),
                  if (result.hasDescription) ...[
                    const SizedBox(height: 2),
                    Text(
                      result.description ?? result.category!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                  if (!result.isValid) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Invalid format - should be Letter + 4 digits',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            
            // Remove Button
            IconButton(
              icon: const Icon(Icons.close, size: 26),
              onPressed: () => onRemove(result.code),
              style: IconButton.styleFrom(
                minimumSize: const Size(32, 32),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SymptomsInputSection extends ConsumerStatefulWidget {
  @override
  ConsumerState<_SymptomsInputSection> createState() => _SymptomsInputSectionState();
}

class _SymptomsInputSectionState extends ConsumerState<_SymptomsInputSection> {
  late TextEditingController _symptomsController;

  @override
  void initState() {
    super.initState();
    _symptomsController = TextEditingController();
  }

  @override
  void dispose() {
    _symptomsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dtcState = ref.watch(dtcStateProvider);
    final dtcNotifier = ref.read(dtcStateProvider.notifier);
    final theme = Theme.of(context);

    // Update controller text when state changes
    if (_symptomsController.text != dtcState.symptoms) {
      _symptomsController.text = dtcState.symptoms;
      _symptomsController.selection = TextSelection.fromPosition(
        TextPosition(offset: _symptomsController.text.length),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Symptoms Description',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Describe what symptoms you\'re experiencing with the vehicle',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 16),
        
        TextFormField(
          controller: _symptomsController,
          onChanged: dtcNotifier.updateSymptoms,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context)!.symptomsLabel,
            hintText: AppLocalizations.of(context)!.symptomsHint,
            errorText: dtcState.showValidation && !dtcState.hasSymptoms
                ? 'Please describe the symptoms you\'re experiencing'
                : null,
            counterText: '${dtcState.symptoms.length}/500',
          ),
          maxLines: 4,
          maxLength: 500,
        ),
        
        // Quick Symptom Examples
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _QuickSymptomChip('Engine rough idle', dtcNotifier),
            _QuickSymptomChip('Poor acceleration', dtcNotifier),
            _QuickSymptomChip('Check engine light', dtcNotifier),
            _QuickSymptomChip('Hard starting', dtcNotifier),
            _QuickSymptomChip('Unusual noises', dtcNotifier),
          ],
        ),
      ],
    );
  }
}

class _QuickSymptomChip extends StatelessWidget {
  final String symptom;
  final DtcStateNotifier notifier;

  const _QuickSymptomChip(this.symptom, this.notifier);

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(symptom),
      onPressed: () {
        final currentSymptoms = notifier.state.symptoms;
        final newSymptoms = currentSymptoms.isEmpty 
            ? symptom 
            : '$currentSymptoms, $symptom';
        notifier.updateSymptoms(newSymptoms);
      },
    );
  }
}

class _ActionButtons extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dtcState = ref.watch(dtcStateProvider);
    final dtcNotifier = ref.read(dtcStateProvider.notifier);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Main Action Button
        FilledButton.icon(
          onPressed: () {
            if (dtcState.canProceed) {
              context.go('/'); // Navigate to chat screen
            } else {
              // Enable validation to show errors
              dtcNotifier.enableValidation();
            }
          },
          icon: const Icon(Icons.psychology),
          label: Text(AppLocalizations.of(context)!.generateDiagnosis),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        
        const SizedBox(height: 12),
        
        // Secondary Actions
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  ref.read(dtcStateProvider.notifier).clearAll();
                },
                icon: const Icon(Icons.clear_all, size: 26),
                label: Text(AppLocalizations.of(context)!.clearAll),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.home, size: 26),
                label: Text(AppLocalizations.of(context)!.home),
              ),
            ),
          ],
        ),
        
        // Progress Indicator
        if (!dtcState.canProceed) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete the following to continue:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                _RequirementItem(
                  'Enter valid DTC codes (optional)',
                  dtcState.hasValidDtcs,
                ),
                _RequirementItem(
                  'Describe symptoms',
                  dtcState.hasSymptoms,
                ),
                if (dtcState.hasInvalidDtcs)
                  _RequirementItem(
                    'Fix invalid DTC codes',
                    false,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RequirementItem extends StatelessWidget {
  final String text;
  final bool completed;

  const _RequirementItem(this.text, this.completed);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            completed ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 26,
            color: completed 
                ? theme.colorScheme.primary 
                : theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: completed 
                  ? theme.colorScheme.primary 
                  : theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// Text formatter to convert input to uppercase
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}