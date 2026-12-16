import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

const _emerald = Color(0xFF075B50);
const _cream = Color(0xFFF8F5ED);
const _gold = Color(0xFFD6AD62);
const _sage = Color(0xFFA8BDB4);

class CommitmentPercentageCard extends StatefulWidget {
  const CommitmentPercentageCard({
    required this.progress,
    required this.loading,
    required this.progressKey,
    super.key,
  });

  final double progress;
  final bool loading;
  final Key progressKey;

  @override
  State<CommitmentPercentageCard> createState() =>
      _CommitmentPercentageCardState();
}

class _CommitmentPercentageCardState extends State<CommitmentPercentageCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _progressAnimation;

  double get _targetProgress =>
      (widget.loading ? 0.0 : widget.progress).clamp(0.0, 1.0).toDouble();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      value: 1,
    );
    _progressAnimation = AlwaysStoppedAnimation(_targetProgress);
  }

  @override
  void didUpdateWidget(covariant CommitmentPercentageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _targetProgress;
    if (oldWidget.progressKey != widget.progressKey ||
        oldWidget.loading != widget.loading ||
        oldWidget.progress != widget.progress) {
      final current = _progressAnimation.value;
      _progressAnimation = Tween<double>(begin: current, end: target).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final cardColor = dark ? AppColors.darkBackground : Colors.white;
    final progressColor = dark ? _gold : _emerald;
    final trackColor = _sage;
    final contentColor = dark ? Colors.white : _emerald;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cardHeight = (width * .60).clamp(210.0, 244.0).toDouble();
        final ringSize = math
            .min(cardHeight * .80, width * .52)
            .clamp(160.0, 190.0)
            .toDouble();

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final animatedProgress = _progressAnimation.value.clamp(0.0, 1.0);
            return Container(
              height: cardHeight,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: (dark ? AppColors.darkBorder : _gold).withValues(
                    alpha: .75,
                  ),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: cardColor.withValues(alpha: dark ? .28 : .18),
                    blurRadius: 18,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: cardColor),
                    Positioned.fill(
                      child: Center(
                        child: SizedBox.square(
                          dimension: ringSize,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: CircularProgressIndicator(
                                  value: animatedProgress,
                                  strokeWidth: 14,
                                  backgroundColor: trackColor.withValues(
                                    alpha: .92,
                                  ),
                                  color: progressColor,
                                  strokeCap: StrokeCap.round,
                                  constraints: BoxConstraints.tightFor(
                                    width: ringSize,
                                    height: ringSize,
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: CommitmentProgressMarkerPainter(
                                    progress: animatedProgress,
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.mosque_rounded,
                                    size: 37,
                                    color: dark ? _gold : _emerald,
                                  ),
                                  const SizedBox(height: 1),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 250),
                                    child: Text(
                                      widget.loading
                                          ? '…'
                                          : '${(animatedProgress * 100).round()}%',
                                      textAlign: TextAlign.center,
                                      key: ValueKey(
                                        widget.loading
                                            ? 'loading'
                                            : (animatedProgress * 100).round(),
                                      ),
                                      style: theme.textTheme.headlineLarge
                                          ?.copyWith(
                                            color: contentColor,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    'نسبة الالتزام',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: dark ? _cream : _emerald,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const _GoldFlourish(),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class CommitmentProgressMarkerPainter extends CustomPainter {
  CommitmentProgressMarkerPainter({required this.progress});

  final double progress;

  Offset markerCenter(Size size) {
    final value = progress.clamp(0.0, 1.0);
    final radius = size.shortestSide / 2 - 7;
    final angle = -math.pi / 2 + (2 * math.pi * value);
    return Offset(
      size.width / 2 + math.cos(angle) * radius,
      size.height / 2 + math.sin(angle) * radius,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = markerCenter(size);
    canvas.drawCircle(
      center,
      8,
      Paint()
        ..color = _cream
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(center, 6, Paint()..color = _gold);
    canvas.drawCircle(
      Offset(center.dx - 1.5, center.dy - 1.5),
      1.4,
      Paint()..color = Colors.white.withValues(alpha: .88),
    );
  }

  @override
  bool shouldRepaint(covariant CommitmentProgressMarkerPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _GoldFlourish extends StatelessWidget {
  const _GoldFlourish();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 82,
    height: 8,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 29, height: 1.5, color: _gold),
        const SizedBox(width: 4),
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(width: 6, height: 6, color: _gold),
        ),
        const SizedBox(width: 4),
        Container(width: 29, height: 1.5, color: _gold),
      ],
    ),
  );
}
