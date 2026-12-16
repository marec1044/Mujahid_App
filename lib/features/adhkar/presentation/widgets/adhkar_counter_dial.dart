import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/adhkar_formatters.dart';
import 'package:mujahid/shared/theme/worship_palette.dart';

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
    final palette = WorshipPalette.of(context);
    final completed = widget.count >= widget.target;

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
          child: Container(
            width: 184,
            height: 184,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.gold.withValues(alpha: 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.gold.withValues(alpha: 0.12),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.button,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (completed)
                    Icon(Icons.check_rounded, size: 48, color: palette.gold)
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        arabicDigits(widget.count),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 52,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: palette.gold,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'من ${arabicDigits(widget.target)} تكرارات',
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      color: Color(0xCCFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    completed ? 'تمّ الذكر' : 'اضغط للعد',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5,
                      color: Color(0x99FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
