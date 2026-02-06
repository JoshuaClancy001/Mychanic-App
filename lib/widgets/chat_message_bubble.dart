import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_message.dart';

class ChatMessageBubble extends ConsumerWidget {
  final ChatMessage message;
  final VoidCallback? onTap;
  final bool showTimestamp;
  final bool showPerformanceData;

  const ChatMessageBubble({
    super.key,
    required this.message,
    this.onTap,
    this.showTimestamp = true,
    this.showPerformanceData = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    
    if (message.isLoading) {
      return _buildLoadingBubble(theme);
    }

    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          mainAxisAlignment: message.isUser 
              ? MainAxisAlignment.end 
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.isUser) _buildAvatarIcon(theme),
            if (!message.isUser) const SizedBox(width: 8),
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                decoration: BoxDecoration(
                  color: _getBubbleColor(theme),
                  borderRadius: BorderRadius.circular(16).copyWith(
                    bottomLeft: message.isUser 
                        ? const Radius.circular(16) 
                        : const Radius.circular(4),
                    bottomRight: message.isUser 
                        ? const Radius.circular(4) 
                        : const Radius.circular(16),
                  ),
                  border: message.type == ChatMessageType.systemMessage
                      ? Border.all(
                          color: theme.colorScheme.outline.withValues(alpha: 0.3),
                          width: 1,
                        )
                      : null,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.type != ChatMessageType.text) 
                      _buildMessageTypeChip(theme),
                    
                    if (message.hasStepReference)
                      _buildStepReference(theme),
                    
                    _buildMessageContent(theme),
                    
                    if (showTimestamp || showPerformanceData)
                      _buildMessageFooter(theme),
                  ],
                ),
              ),
            ),
            if (message.isUser) const SizedBox(width: 8),
            if (message.isUser) _buildUserAvatar(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingBubble(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAvatarIcon(theme),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16).copyWith(
                bottomLeft: const Radius.circular(4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  message.content,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarIcon(ThemeData theme) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.build,
        color: theme.colorScheme.onPrimary,
        size: 26,
      ),
    );
  }

  Widget _buildUserAvatar(ThemeData theme) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: theme.colorScheme.secondary,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.person,
        color: theme.colorScheme.onSecondary,
        size: 26,
      ),
    );
  }

  Widget _buildMessageTypeChip(ThemeData theme) {
    if (message.type == ChatMessageType.text || 
        message.type == ChatMessageType.systemMessage) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Chip(
        label: Text(
          message.type.displayName,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: _getTypeChipColor(theme),
        side: BorderSide.none,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
    );
  }

  Widget _buildStepReference(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.link,
            size: 26,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 4),
          Text(
            'References Step',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageContent(ThemeData theme) {
    return _buildFormattedText(message.content, theme);
  }
  
  Widget _buildFormattedText(String text, ThemeData theme) {
    final List<Widget> widgets = [];
    final lines = text.split('\n');
    
    for (final line in lines) {
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }
      
      // H1 header (# )
      if (line.startsWith('# ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: SelectableText(
              line.substring(2),
              style: theme.textTheme.titleLarge?.copyWith(
                color: _getTextColor(theme),
                fontWeight: FontWeight.bold,
                height: 1.3,
              ),
            ),
          ),
        );
        continue;
      }
      
      // H3 header (### )
      if (line.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: SelectableText(
              line.substring(4),
              style: theme.textTheme.titleMedium?.copyWith(
                color: _getTextColor(theme),
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        );
        continue;
      }
      
      // Build text with inline formatting
      widgets.add(_buildInlineFormattedText(line, theme));
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
  
  Widget _buildInlineFormattedText(String text, ThemeData theme) {
    final List<InlineSpan> spans = [];
    final RegExp boldPattern = RegExp(r'\*\*([^\*]+)\*\*');
    int lastIndex = 0;
    
    for (final match in boldPattern.allMatches(text)) {
      // Add text before bold
      if (match.start > lastIndex) {
        spans.add(TextSpan(
          text: text.substring(lastIndex, match.start),
        ));
      }
      
      // Add bold text
      spans.add(TextSpan(
        text: match.group(1),
        style: const TextStyle(fontWeight: FontWeight.bold),
      ));
      
      lastIndex = match.end;
    }
    
    // Add remaining text
    if (lastIndex < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastIndex),
      ));
    }
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SelectableText.rich(
        TextSpan(
          children: spans,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: _getTextColor(theme),
            height: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageFooter(ThemeData theme) {
    final footerParts = <String>[];
    
    if (showTimestamp) {
      footerParts.add(message.formattedTimestamp);
    }
    
    if (showPerformanceData && message.hasPerformanceData) {
      footerParts.add(message.performanceSummary);
    }

    if (footerParts.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        footerParts.join(' • '),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          fontSize: 10,
        ),
      ),
    );
  }

  Color _getBubbleColor(ThemeData theme) {
    if (message.isUser) {
      return theme.colorScheme.primary;
    }
    
    switch (message.type) {
      case ChatMessageType.systemMessage:
        return theme.colorScheme.surfaceContainerHighest;
      case ChatMessageType.troubleshooting:
        return theme.colorScheme.errorContainer.withValues(alpha: 0.7);
      case ChatMessageType.alternative:
        return theme.colorScheme.tertiaryContainer.withValues(alpha: 0.7);
      case ChatMessageType.stepReference:
        return theme.colorScheme.primaryContainer.withValues(alpha: 0.7);
      default:
        return theme.colorScheme.surfaceContainer;
    }
  }

  Color _getTextColor(ThemeData theme) {
    if (message.isUser) {
      return theme.colorScheme.onPrimary;
    }
    
    switch (message.type) {
      case ChatMessageType.systemMessage:
        return theme.colorScheme.onSurface.withValues(alpha: 0.8);
      case ChatMessageType.troubleshooting:
        return theme.colorScheme.onErrorContainer;
      case ChatMessageType.alternative:
        return theme.colorScheme.onTertiaryContainer;
      case ChatMessageType.stepReference:
        return theme.colorScheme.onPrimaryContainer;
      default:
        return theme.colorScheme.onSurface;
    }
  }

  Color _getTypeChipColor(ThemeData theme) {
    switch (message.type) {
      case ChatMessageType.clarification:
        return theme.colorScheme.primaryContainer.withValues(alpha: 0.5);
      case ChatMessageType.alternative:
        return theme.colorScheme.tertiaryContainer.withValues(alpha: 0.5);
      case ChatMessageType.troubleshooting:
        return theme.colorScheme.errorContainer.withValues(alpha: 0.5);
      case ChatMessageType.stepReference:
        return theme.colorScheme.secondaryContainer.withValues(alpha: 0.5);
      default:
        return theme.colorScheme.surfaceContainerHighest;
    }
  }
}
