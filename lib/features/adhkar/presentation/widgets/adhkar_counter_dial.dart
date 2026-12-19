import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/adhkar_formatters.dart';
import '../../../../shared/widgets/app_page_chrome.dart';

class AdhkarCounterDial extends StatefulWidget {
  const AdhkarCounterDial({
    super.key,
    required this.count,
    required this.target,
    required this.onTap,
    this.enabled = true,
  });

  final int count;
  final int target;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<AdhkarCounterDial> createState() => _AdhkarCounterDialState();
}

class _AdhkarCounterDialState extends State<AdhkarCounterDial> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppPageColors.of(context);
    final completed = widget.count >= widget.target;
    final progress = widget.target <= 0
        ? 0.0
        : (widget.count / widget.target).clamp(0.0, 1.0);

    return Semantics(
      button: true,
      label: 'عداد التكرار',
      value: '${widget.count} من ${widget.target}',
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onTap();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: SizedBox(
            width: 184,
            height: 184,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 6,
                    strokeCap: StrokeCap.round,
                    backgroundColor: colors.track,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  ),
                ),
                Container(
                  width: 156,
                  height: 156,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: completed ? colors.accent : colors.card,
                    border: Border.all(
                      color: completed ? colors.accent : colors.border,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (completed)
                        Icon(
                          Icons.check_rounded,
                          size: 46,
                          color: colors.onAccent,
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              arabicDigits(widget.count),
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontSize: 50,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                color: colors.accent,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        'من ${arabicDigits(widget.target)} تكرارات',
                        textDirection: TextDirection.rtl,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11.5,
                          color: completed
                              ? colors.onAccent.withValues(alpha: .85)
                              : colors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        completed ? 'تمّ الذكر' : 'اضغط للعد',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: completed
                              ? colors.onAccent.withValues(alpha: .75)
                              : colors.muted.withValues(alpha: .8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
