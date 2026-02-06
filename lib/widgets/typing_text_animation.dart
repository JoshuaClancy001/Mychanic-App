import 'package:flutter/material.dart';

/// Industry standard: ChatGPT-style typing animation widget
/// Animates text character by character with customizable speed
class TypingTextAnimation extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration typingSpeed;
  final VoidCallback? onComplete;
  
  const TypingTextAnimation({
    super.key,
    required this.text,
    this.style,
    this.typingSpeed = const Duration(milliseconds: 30), // Fast typing like ChatGPT
    this.onComplete,
  });

  @override
  State<TypingTextAnimation> createState() => _TypingTextAnimationState();
}

class _TypingTextAnimationState extends State<TypingTextAnimation> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<int> _characterCount;
  
  @override
  void initState() {
    super.initState();
    
    final duration = widget.typingSpeed * widget.text.length;
    _controller = AnimationController(
      duration: duration,
      vsync: this,
    );
    
    _characterCount = StepTween(
      begin: 0,
      end: widget.text.length,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.linear,
    ));
    
    _controller.forward().then((_) {
      if (widget.onComplete != null) {
        widget.onComplete!();
      }
    });
  }
  
  @override
  void didUpdateWidget(TypingTextAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // If text changed, restart animation
    if (oldWidget.text != widget.text) {
      _controller.stop();
      final duration = widget.typingSpeed * widget.text.length;
      _controller.duration = duration;
      
      _characterCount = StepTween(
        begin: 0,
        end: widget.text.length,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Curves.linear,
      ));
      
      _controller.forward(from: 0).then((_) {
        if (widget.onComplete != null) {
          widget.onComplete!();
        }
      });
    }
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _characterCount,
      builder: (context, child) {
        final text = widget.text.substring(0, _characterCount.value);
        return Text(
          text,
          style: widget.style,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        );
      },
    );
  }
}

/// Simplified version that shows text immediately without animation
/// Useful for previously loaded sessions
class StaticText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  
  const StaticText({
    super.key,
    required this.text,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: style,
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
    );
  }
}



