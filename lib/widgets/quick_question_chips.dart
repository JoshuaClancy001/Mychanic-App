import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../providers/stepper_chat_provider.dart';
import '../utils/app_theme.dart';

class QuickQuestionChips extends StatelessWidget {
  final List<QuickQuestion> questions;
  final Function(QuickQuestion) onQuestionTap;
  final bool isLoading;

  const QuickQuestionChips({
    super.key,
    required this.questions,
    required this.onQuestionTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (questions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: questions.map((question) {
        return _QuickQuestionChip(
          question: question,
          onTap: () => onQuestionTap(question),
          isEnabled: !isLoading,
          theme: theme,
        );
      }).toList(),
    );
  }
}

class _QuickQuestionChip extends StatelessWidget {
  final QuickQuestion question;
  final VoidCallback onTap;
  final bool isEnabled;
  final ThemeData theme;

  const _QuickQuestionChip({
    required this.question,
    required this.onTap,
    required this.isEnabled,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = _getChipColor(question.type);
    
    return ActionChip(
      label: Text(question.text),
      onPressed: isEnabled ? onTap : null,
      avatar: _getChipIcon(question.type),
      backgroundColor: chipColor.withValues(alpha: 0.1),
      side: BorderSide(
        color: chipColor.withValues(alpha: 0.3),
        width: 1,
      ),
      labelStyle: theme.textTheme.labelMedium?.copyWith(
        color: isEnabled ? chipColor : theme.colorScheme.onSurface.withValues(alpha: 0.5),
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      pressElevation: isEnabled ? 2 : 0,
      elevation: 0,
    );
  }

  Color _getChipColor(ChatMessageType type) {
    switch (type) {
      case ChatMessageType.clarification:
        return AppTheme.techBlue;
      case ChatMessageType.alternative:
        return AppTheme.warningOrange;
      case ChatMessageType.troubleshooting:
        return AppTheme.errorRed;
      case ChatMessageType.stepReference:
        return AppTheme.successGreen;
      default:
        return AppTheme.techBlue;
    }
  }

  Widget? _getChipIcon(ChatMessageType type) {
    IconData iconData;
    Color iconColor = _getChipColor(type);

    switch (type) {
      case ChatMessageType.clarification:
        iconData = Icons.help_outline;
        break;
      case ChatMessageType.alternative:
        iconData = Icons.alt_route;
        break;
      case ChatMessageType.troubleshooting:
        iconData = Icons.build_circle;
        break;
      case ChatMessageType.stepReference:
        iconData = Icons.info_outline;
        break;
      default:
        iconData = Icons.chat_bubble_outline;
    }

    return Icon(
      iconData,
      size: 26,
      color: isEnabled ? iconColor : theme.colorScheme.onSurface.withValues(alpha: 0.5),
    );
  }
}

/// Pre-built quick questions for common scenarios
class CommonQuickQuestions {
  static List<QuickQuestion> getStepQuestions(String stepId) {
    return [
      QuickQuestion(
        text: 'Need help?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Alternatives?',
        type: ChatMessageType.alternative,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'What if stuck?',
        type: ChatMessageType.troubleshooting,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Safety concerns?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
    ];
  }

  static List<QuickQuestion> getTroubleshootingQuestions(String stepId) {
    return [
      QuickQuestion(
        text: 'Different results?',
        type: ChatMessageType.troubleshooting,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Tool alternatives?',
        type: ChatMessageType.alternative,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Next steps?',
        type: ChatMessageType.stepReference,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Explain further?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
    ];
  }

  static List<QuickQuestion> getFailureQuestions(String stepId) {
    return [
      QuickQuestion(
        text: 'Why did this fail?',
        type: ChatMessageType.troubleshooting,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'What to check next?',
        type: ChatMessageType.stepReference,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Alternative approach?',
        type: ChatMessageType.alternative,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Common causes?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
    ];
  }

  static List<QuickQuestion> getSuccessQuestions(String stepId) {
    return [
      QuickQuestion(
        text: 'What\'s next?',
        type: ChatMessageType.stepReference,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Verify results?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
      QuickQuestion(
        text: 'Any precautions?',
        type: ChatMessageType.clarification,
        stepId: stepId,
      ),
    ];
  }
}

