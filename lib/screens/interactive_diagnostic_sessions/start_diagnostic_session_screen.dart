import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/services/diagnostic_ai_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Entry screen to start a new interactive diagnostic session
class StartDiagnosticSessionScreen extends ConsumerStatefulWidget {
  const StartDiagnosticSessionScreen({super.key});

  @override
  ConsumerState<StartDiagnosticSessionScreen> createState() =>
      _StartDiagnosticSessionScreenState();
}

class _StartDiagnosticSessionScreenState
    extends ConsumerState<StartDiagnosticSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _yearController = TextEditingController();
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  final _vinController = TextEditingController();
  final _dtcController = TextEditingController();
  final _symptomsController = TextEditingController();

  final List<String> _dtcCodes = [];
  bool _useExampleTree = false;

  @override
  void initState() {
    super.initState();
    // Set to mock mode
    DiagnosticAIProvider.setMode(DiagnosticAIMode.mock);

    // Pre-fill with example data for testing
    _yearController.text = '2015';
    _makeController.text = 'Honda';
    _modelController.text = 'Civic';
    _vinController.text = '1HGCR2F3XFA123456';
    _symptomsController.text = 'Engine rough idle, poor acceleration';
    _dtcCodes.addAll(['P0101', 'P0171']);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _makeController.dispose();
    _modelController.dispose();
    _vinController.dispose();
    _dtcController.dispose();
    _symptomsController.dispose();
    super.dispose();
  }

  void _addDtcCode() {
    final code = _dtcController.text.trim().toUpperCase();
    if (code.isNotEmpty && !_dtcCodes.contains(code)) {
      setState(() {
        _dtcCodes.add(code);
        _dtcController.clear();
      });
    }
  }

  void _removeDtcCode(String code) {
    setState(() {
      _dtcCodes.remove(code);
    });
  }

  Future<void> _startSession() async {
    if (!_formKey.currentState!.validate()) return;
    if (_dtcCodes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one DTC code')),
      );
      return;
    }

    final vehicle = Vehicle(
      year: int.parse(_yearController.text),
      make: _makeController.text.trim(),
      model: _modelController.text.trim(),
      vin: _vinController.text.trim(),
    );

    final symptoms = _symptomsController.text.trim();

    if (_useExampleTree) {
      // Load the complete example tree
      await ref
          .read(diagnosticSessionProvider.notifier)
          .loadExampleTree(
            vehicle: vehicle,
            dtcCodes: _dtcCodes,
            symptoms: symptoms,
          );
    } else {
      // Start a new session step by step
      await ref
          .read(diagnosticSessionProvider.notifier)
          .startNewSession(
            vehicle: vehicle,
            dtcCodes: _dtcCodes,
            symptoms: symptoms,
          );
    }

    if (mounted && ref.read(diagnosticSessionProvider).sessionId != null) {
      context.push('/interactive-diagnostic-flow');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionState = ref.watch(diagnosticSessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Start Diagnostic Session'),
        backgroundColor: AppTheme.mychanicBlue,
        foregroundColor: Colors.white,
      ),
      body: sessionState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Mode selection
                    Card(
                      elevation: 0,
                      color: AppTheme.backgroundGray,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: AppTheme.lightGray.withOpacity(0.5),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.science,
                                  color: AppTheme.primaryColor,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Test Mode',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.charcoal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              title: const Text('Load Complete Example Tree'),
                              subtitle: const Text(
                                'Pre-load a full diagnostic flow with all node types',
                              ),
                              value: _useExampleTree,
                              onChanged: (value) {
                                setState(() => _useExampleTree = value);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Vehicle Information
                    const Text(
                      'Vehicle Information',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _yearController,
                            decoration: const InputDecoration(
                              labelText: 'Year',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.calendar_today),
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Required';
                              }
                              final year = int.tryParse(value);
                              if (year == null || year < 1900 || year > 2030) {
                                return 'Invalid year';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _makeController,
                            decoration: const InputDecoration(
                              labelText: 'Make',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.directions_car),
                            ),
                            validator: (value) =>
                                value?.isEmpty ?? true ? 'Required' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _modelController,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.build),
                      ),
                      validator: (value) =>
                          value?.isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _vinController,
                      decoration: const InputDecoration(
                        labelText: 'VIN (Optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.vpn_key),
                      ),
                      maxLength: 17,
                      textCapitalization: TextCapitalization.characters,
                    ),
                    const SizedBox(height: 24),

                    // DTC Codes
                    const Text(
                      'Diagnostic Trouble Codes',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _dtcController,
                            decoration: InputDecoration(
                              labelText: 'DTC Code',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(
                                Icons.code,
                                color: AppTheme.primaryColor,
                              ),
                              hintText: 'e.g., P0101',
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.add_circle),
                                onPressed: _addDtcCode,
                              ),
                            ),
                            textCapitalization: TextCapitalization.characters,
                            onFieldSubmitted: (_) => _addDtcCode(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_dtcCodes.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _dtcCodes.map((code) {
                          return Chip(
                            label: Text(code),
                            backgroundColor: AppTheme.primaryColor.withOpacity(
                              0.2,
                            ),
                            deleteIcon: const Icon(Icons.close, size: 18),
                            onDeleted: () => _removeDtcCode(code),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 24),

                    // Symptoms
                    const Text(
                      'Symptoms',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _symptomsController,
                      decoration: const InputDecoration(
                        labelText: 'Describe the symptoms',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.description),
                        hintText: 'e.g., Engine rough idle, poor acceleration',
                      ),
                      maxLines: 3,
                      validator: (value) =>
                          value?.isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 32),

                    // Start Button
                    ElevatedButton(
                      onPressed: _startSession,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.play_arrow),
                          const SizedBox(width: 8),
                          Text(
                            _useExampleTree
                                ? 'Load Example & Start'
                                : 'Start Diagnostic Session',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (sessionState.error != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        color: AppTheme.errorRed.withOpacity(0.1),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.error, color: AppTheme.errorRed),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  sessionState.error!,
                                  style: const TextStyle(
                                    color: AppTheme.errorRed,
                                  ),
                                ),
                              ),
                            ],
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
}
