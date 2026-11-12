import 'dart:async';

import 'package:flutter/material.dart';

void showAssistantToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_rounded,
}) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _AssistantToast(
      message: message,
      icon: icon,
      onFinished: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _AssistantToast extends StatefulWidget {
  const _AssistantToast({
    required this.message,
    required this.icon,
    required this.onFinished,
  });

  final String message;
  final IconData icon;
  final VoidCallback onFinished;

  @override
  State<_AssistantToast> createState() => _AssistantToastState();
}

class _AssistantToastState extends State<_AssistantToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 240),
  );
  late final Timer _dismissTimer;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _dismissTimer = Timer(const Duration(milliseconds: 1250), () {
      if (!mounted) return;
      _controller.reverse().whenComplete(widget.onFinished);
    });
  }

  @override
  void dispose() {
    _dismissTimer.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: 0,
      right: 0,
      bottom: MediaQuery.paddingOf(context).bottom + 22,
      child: IgnorePointer(
        child: Center(
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: _controller,
              curve: Curves.easeOut,
              reverseCurve: Curves.easeIn,
            ),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(.2, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ),
              ),
              child: Material(
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(24),
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(widget.icon, size: 17, color: scheme.onInverseSurface),
                      const SizedBox(width: 7),
                      Text(
                        widget.message,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.onInverseSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
