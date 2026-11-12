import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'assistant_suggestion_chip.dart';

class AssistantWelcomePanel extends StatelessWidget {
  const AssistantWelcomePanel({super.key, required this.onSuggestionSelected});

  final ValueChanged<String> onSuggestionSelected;

  static const _suggestions = [
    'ما الأعمال الصالحة؟',
    'كيف أهدأ عند القلق؟',
    'ما معنى آية؟',
    'هل هذا الحديث صحيح؟',
    'ما أذكار الصباح؟',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 530;
        return SingleChildScrollView(
              padding: EdgeInsetsDirectional.fromSTEB(
                20,
                compact ? 6 : 22,
                20,
                12,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - (compact ? 22 : 34))
                      .clamp(0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                  mainAxisAlignment: compact
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Text(
                      'كيف أساعدك اليوم؟',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: scheme.primary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'اسأل عمّا يشغلك من أمور دينك، وسأساعدك بإذن الله.',
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.55,
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 17 : 26),
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: scheme.outlineVariant.withValues(alpha: .7),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'اختر سؤالًا',
                            textDirection: TextDirection.rtl,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: scheme.outlineVariant.withValues(alpha: .7),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    for (
                      var index = 0;
                      index < _suggestions.length;
                      index++
                    ) ...[
                      if (index > 0) SizedBox(height: compact ? 4 : 7),
                      AssistantSuggestionChip(
                        label: _suggestions[index],
                        onPressed: () =>
                            onSuggestionSelected(_suggestions[index]),
                      ),
                    ],
                  ],
                    ),
                  ),
                ),
              ),
            );
      },
    );
  }
}

class AssistantWelcomeBackground extends StatefulWidget {
  const AssistantWelcomeBackground({super.key});

  @override
  State<AssistantWelcomeBackground> createState() =>
      _AssistantWelcomeBackgroundState();
}

class _AssistantWelcomeBackgroundState extends State<AssistantWelcomeBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool? _reduceMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 84),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion == _reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _controller.stop();
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final isDark = theme.brightness == Brightness.dark;
      final size = math.min(
        constraints.maxHeight * .34,
        MediaQuery.sizeOf(context).height * .35,
      ).toDouble();
      final baseColor = isDark ? scheme.surface : const Color(0xFFFFFEF9);
      final fadeColor = isDark ? scheme.surface : Colors.white;
      final highlightColor = isDark
          ? const Color(0xFF70BFB0)
          : const Color(0xFFF9FFFA);
      final sage = isDark
          ? Color.lerp(scheme.primary, const Color(0xFF2D8B7D), .42)!
          : const Color(0xFF82B99A);
      final turquoise = isDark
          ? Color.lerp(scheme.primary, const Color(0xFF2C9991), .48)!
          : const Color(0xFF62ADA2);
      final layers = [
        _SilkCloudLayer(
          color: sage,
          opacity: isDark ? .19 : .41,
          startY: isDark ? -.02 : .08,
          middleY: isDark ? .60 : .42,
          endY: isDark ? .12 : .25,
          thickness: isDark ? .24 : .52,
          horizontalSpeed: 1,
          verticalSpeed: 2,
          phaseX: .4,
          phaseY: 1.2,
          reverse: false,
        ),
        _SilkCloudLayer(
          color: turquoise,
          opacity: isDark ? .17 : .37,
          startY: .34,
          middleY: isDark ? .05 : -.04,
          endY: .74,
          thickness: isDark ? .19 : .43,
          horizontalSpeed: 2,
          verticalSpeed: 1,
          phaseX: 2.1,
          phaseY: 3.2,
          reverse: true,
        ),
        _SilkCloudLayer(
          color: isDark ? scheme.primary : const Color(0xFF78B696),
          opacity: isDark ? .16 : .34,
          startY: isDark ? .64 : .63,
          middleY: .32,
          endY: .19,
          thickness: isDark ? .15 : .36,
          horizontalSpeed: 2,
          verticalSpeed: 2,
          phaseX: 4.4,
          phaseY: .7,
          reverse: false,
        ),
        _SilkCloudLayer(
          color: isDark ? turquoise : const Color(0xFFCEE3D3),
          opacity: isDark ? .14 : .48,
          startY: isDark ? .47 : .46,
          middleY: .66,
          endY: .36,
          thickness: isDark ? .13 : .30,
          horizontalSpeed: 1,
          verticalSpeed: 2,
          phaseX: 5.3,
          phaseY: 2.4,
          reverse: true,
        ),
      ];

      return IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            child: SizedBox(
              width: constraints.maxWidth,
              height: size,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.alphaBlend(
                              scheme.primary.withValues(
                                alpha: isDark ? .12 : .055,
                              ),
                              baseColor,
                            ),
                            Color.alphaBlend(
                              scheme.primary.withValues(
                                alpha: isDark ? .065 : .028,
                              ),
                              baseColor,
                            ),
                            fadeColor,
                          ],
                          stops: const [0, .54, 1],
                        ),
                      ),
                    ),
                    CustomPaint(
                      painter: _SilkCloudPainter(
                        animation: _reduceMotion == true ? null : _controller,
                        staticProgress: .21,
                        layers: layers,
                        fadeColor: fadeColor,
                        highlightColor: highlightColor,
                        blurFactor: isDark ? .26 : .12,
                      ),
                      willChange: _reduceMotion != true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _SilkCloudLayer {
  const _SilkCloudLayer({
    required this.color,
    required this.opacity,
    required this.startY,
    required this.middleY,
    required this.endY,
    required this.thickness,
    required this.horizontalSpeed,
    required this.verticalSpeed,
    required this.phaseX,
    required this.phaseY,
    required this.reverse,
  });

  final Color color;
  final double opacity;
  final double startY;
  final double middleY;
  final double endY;
  final double thickness;
  final int horizontalSpeed;
  final int verticalSpeed;
  final double phaseX;
  final double phaseY;
  final bool reverse;
}

class _SilkCloudPainter extends CustomPainter {
  _SilkCloudPainter({
    required this.animation,
    required this.staticProgress,
    required this.layers,
    required this.fadeColor,
    required this.highlightColor,
    required this.blurFactor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final List<_SilkCloudLayer> layers;
  final Color fadeColor;
  final Color highlightColor;
  final double blurFactor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final progress = animation?.value ?? staticProgress;
    final phase = progress * math.pi * 2;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    for (final layer in layers) {
      final horizontalPhase = phase * layer.horizontalSpeed;
      final verticalPhase = phase * layer.verticalSpeed;
      final horizontalDrift =
          math.sin(horizontalPhase + layer.phaseX) * size.width * .16;
      final verticalDrift =
          math.sin(verticalPhase + layer.phaseY) * size.height * .17;
      final shapeChange = math.sin(phase + layer.phaseX);
      final start = Offset(
        size.width * (layer.reverse ? 1.16 : -.16) + horizontalDrift,
        size.height * layer.startY + verticalDrift,
      );
      final middle = Offset(
          size.width * (.47 + math.cos(horizontalPhase + layer.phaseY) * .16) +
            horizontalDrift * .35,
        size.height * layer.middleY + verticalDrift,
      );
      final end = Offset(
        size.width * (layer.reverse ? -.16 : 1.16) + horizontalDrift * .7,
        size.height * layer.endY - verticalDrift * .55,
      );
      final firstControlX = size.width * (layer.reverse ? .86 : .14);
      final secondControlX = size.width * (layer.reverse ? .72 : .28);
      final thirdControlX = size.width * (layer.reverse ? .30 : .70);
      final fourthControlX = size.width * (layer.reverse ? .16 : .84);
      final amplitude = size.height * layer.thickness *
          (1 + math.sin(horizontalPhase + layer.phaseY) * .08);
      final upper = Path()
        ..moveTo(start.dx, start.dy - amplitude * .43)
        ..cubicTo(
          firstControlX + horizontalDrift,
          start.dy + amplitude * (.78 + shapeChange * .18) - amplitude * .46,
          secondControlX + horizontalDrift * .2,
          middle.dy - amplitude * (.72 - shapeChange * .16) - amplitude * .48,
          middle.dx,
          middle.dy - amplitude * .48,
        )
        ..cubicTo(
          thirdControlX - horizontalDrift * .2,
          middle.dy + amplitude * (.86 - shapeChange * .14) - amplitude * .48,
          fourthControlX - horizontalDrift * .5,
          end.dy - amplitude * (.74 + shapeChange * .16) - amplitude * .45,
          end.dx,
          end.dy - amplitude * .42,
        )
        ..cubicTo(
          fourthControlX - horizontalDrift * .5,
          end.dy - amplitude * (.74 + shapeChange * .16) + amplitude * .48,
          thirdControlX - horizontalDrift * .2,
          middle.dy + amplitude * (.86 - shapeChange * .14) + amplitude * .48,
          middle.dx,
          middle.dy + amplitude * .48,
        )
        ..cubicTo(
          secondControlX + horizontalDrift * .2,
          middle.dy - amplitude * (.72 - shapeChange * .16) + amplitude * .48,
          firstControlX + horizontalDrift,
          start.dy + amplitude * (.78 + shapeChange * .18) + amplitude * .46,
          start.dx,
          start.dy + amplitude * .43,
        )
        ..close();

      canvas.drawPath(
        upper,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, start.dy - amplitude),
            Offset(size.width, end.dy + amplitude),
            [
              layer.color.withValues(alpha: layer.opacity * .1),
              layer.color.withValues(alpha: layer.opacity * .72),
              highlightColor.withValues(alpha: layer.opacity * .16),
              layer.color.withValues(alpha: layer.opacity * .76),
              layer.color.withValues(alpha: layer.opacity * .18),
              layer.color.withValues(alpha: 0),
            ],
            const [0, .18, .4, .62, .84, 1],
          )
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            amplitude * blurFactor,
          ),
      );
    }

    final fadeStart = size.height * .56;
    canvas.drawRect(
      Rect.fromLTRB(0, fadeStart, size.width, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, fadeStart),
          Offset(0, size.height),
          [fadeColor.withValues(alpha: 0), fadeColor],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SilkCloudPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.staticProgress != staticProgress ||
      oldDelegate.layers != layers ||
      oldDelegate.fadeColor != fadeColor ||
      oldDelegate.highlightColor != highlightColor ||
      oldDelegate.blurFactor != blurFactor;
}
