import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';

class DiagnosticSummaryScreen extends StatelessWidget {
  const DiagnosticSummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.diagnosisSummary),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.summarize,
              size: 66,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.diagnosisSummary,
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 8),
            Text(l10n.comingSoon),
          ],
        ),
      ),
    );
  }
}
