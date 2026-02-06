import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_message.dart';
import '../providers/chat_provider.dart';
import 'chat_message_bubble.dart';
import 'chat_input_field.dart';

class ChatInterface extends ConsumerStatefulWidget {
  final String? referencedStepId;
  final bool showHeader;
  final bool showQuickActions;
  final VoidCallback? onClose;
  final double? height;

  const ChatInterface({
    super.key,
    this.referencedStepId,
    this.showHeader = true,
    this.showQuickActions = true,
    this.onClose,
    this.height,
  });

  @override
  ConsumerState<ChatInterface> createState() => _ChatInterfaceState();
}

class _ChatInterfaceState extends ConsumerState<ChatInterface> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chatState = ref.watch(chatStateProvider);
    final chatNotifier = ref.read(chatStateProvider.notifier);
    
    // Auto-scroll when new messages arrive
    ref.listen(chatStateProvider, (previous, current) {
      if (previous?.messageCount != current.messageCount) {
        _scrollToBottom();
      }
    });

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          if (widget.showHeader) _buildHeader(theme),
          
          Expanded(
            child: _buildMessagesList(chatState, theme),
          ),
          
          if (widget.showQuickActions && widget.referencedStepId == null)
            _buildQuickActions(theme, chatNotifier),
          
          _buildInputField(chatState, chatNotifier),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final chatState = ref.watch(chatStateProvider);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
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
          ),
          const SizedBox(width: 12),
          
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Diagnostic Assistant',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _getStatusText(chatState),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          
          if (widget.onClose != null)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: widget.onClose,
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessagesList(ChatState chatState, ThemeData theme) {
    if (!chatState.isInitialized) {
      return _buildEmptyState(theme);
    }

    final messages = chatState.messages;
    
    if (messages.isEmpty) {
      return _buildEmptyState(theme);
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        return ChatMessageBubble(
          message: message,
          showTimestamp: true,
          showPerformanceData: false,
          onTap: () {
            // Handle message tap if needed
          },
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline,
                size: 34,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Start the conversation',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ask me about the diagnostic steps, request alternatives, or get clarification on anything.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(ThemeData theme, ChatStateNotifier chatNotifier) {
    final quickQuestions = ref.watch(quickQuestionsProvider);
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.5),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Questions',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: quickQuestions.take(4).map((question) {
              return ActionChip(
                label: Text(
                  question.text,
                  style: theme.textTheme.bodySmall,
                ),
                onPressed: () {
                  chatNotifier.sendQuickQuestion(
                    question.text,
                    stepId: widget.referencedStepId ?? question.stepId,
                  );
                },
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                side: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  width: 1,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(ChatState chatState, ChatStateNotifier chatNotifier) {
    return ChatInputField(
      enabled: chatState.canSendMessage,
      referencedStepId: widget.referencedStepId,
      onSendMessage: (message, {type = ChatMessageType.text, stepId}) {
        chatNotifier.sendMessage(
          content: message,
          type: type,
          referencedStepId: stepId ?? widget.referencedStepId,
        );
      },
      hintText: widget.referencedStepId != null
          ? 'Ask about this step...'
          : 'Ask me anything about the diagnosis...',
    );
  }

  String _getStatusText(ChatState chatState) {
    switch (chatState.status) {
      case ChatStatus.initializing:
        return 'Initializing session...';
      case ChatStatus.generating:
        return 'Generating diagnostic steps...';
      case ChatStatus.responding:
        return 'AI is typing...';
      case ChatStatus.ready:
        if (chatState.messageCount > 0) {
          return '${chatState.messageCount} message${chatState.messageCount == 1 ? '' : 's'}';
        }
        return 'Ready to help';
      case ChatStatus.error:
        return 'Connection error';
      default:
        return 'Ready to help';
    }
  }
}
