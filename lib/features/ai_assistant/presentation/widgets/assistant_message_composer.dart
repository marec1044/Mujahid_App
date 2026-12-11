import 'package:flutter/material.dart';

class AssistantMessageComposer extends StatelessWidget {
  const AssistantMessageComposer({
    super.key,
    required this.controller,
    required this.onSend,
    required this.isSending,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSend;
  final bool isSending;

  static const double _height = 48;

  /// عرض منطقة الأخضر العلوية (السهم في مركزها)
  static const double _sendAreaWidth = 52;
  static const double _arrowSize = 25;

  /// عرض ركن المسجد على اليمين
  static const double _mosqueWidth = 96;

  /// حشو الكتابة من اليمين: وهو فارغ (يمين المسجد مباشرة) وأثناء الكتابة
  static const double _textRightPaddingIdle = 64;
  static const double _textRightPaddingTyping = 18;

  void _submit() {
    final text = controller.text.trim();
    if (text.isEmpty || isSending) return;
    onSend(text);
    controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final fieldColor = isDark
        ? Color.alphaBlend(
            scheme.primary.withValues(alpha: .10),
            scheme.surface,
          )
        : Colors.white;
    final tealTop = isDark
        ? Color.lerp(scheme.primary, Colors.black, .10)!
        : const Color(0xFF1F6F66);
    final tealBottom = isDark
        ? Color.lerp(scheme.primary, Colors.black, .45)!
        : const Color(0xFF0B4740);
    final mint = isDark
        ? Color.lerp(scheme.primary, Colors.white, .25)!
        : const Color(0xFFBFD9D0);
    final borderColor = isDark
        ? scheme.primary.withValues(alpha: .30)
        : const Color(0xFFE3E8E5);
    final hintColor = isDark
        ? scheme.onSurface.withValues(alpha: .42)
        : const Color(0xFF66767C).withValues(alpha: .36);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 14, 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: hasText ? 1 : 0),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeInOutCubic,
                  builder: (context, typing, _) {
                    final rightPadding =
                        _textRightPaddingIdle +
                        (_textRightPaddingTyping - _textRightPaddingIdle) *
                            typing;
                    return CustomPaint(
                      painter: _ComposerPainter(
                        height: _height,
                        fieldColor: fieldColor,
                        tealTop: tealTop,
                        tealBottom: tealBottom,
                        mint: mint,
                        borderColor: borderColor,
                        isDark: isDark,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_height / 2),
                        child: Stack(
                          children: [
                            // ركن المسجد: يختفي تمامًا عند الكتابة
                            if (typing < 1)
                              Positioned(
                                right: 0,
                                bottom: 0,
                                width: _mosqueWidth,
                                height: _height,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: (1 - typing) * (isDark ? .35 : 1),
                                    child: ShaderMask(
                                      blendMode: BlendMode.dstIn,
                                      shaderCallback: (rect) =>
                                          const LinearGradient(
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                            colors: [
                                              Color(0x00000000),
                                              Color(0xFF000000),
                                            ],
                                            stops: [0, .4],
                                          ).createShader(rect),
                                      child: ClipRect(
                                        child: OverflowBox(
                                          alignment: Alignment.centerRight,
                                          minWidth: 0,
                                          maxWidth: _height * 3.2,
                                          minHeight: _height,
                                          maxHeight: _height,
                                          child: SizedBox(
                                            width: _height * 3.2,
                                            height: _height,
                                            child: _MosqueImage(isDark: isDark),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            SizedBox(
                              height: _height,
                              child: Row(
                                textDirection: TextDirection.ltr,
                                children: [
                                  // السهم في مركز الأخضر العلوي
                                  SizedBox(
                                    width: _sendAreaWidth,
                                    height: _height,
                                    child: Center(
                                      child: SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: IconButton(
                                          tooltip:
                                              '\u0625\u0631\u0633\u0627\u0644 \u0627\u0644\u0631\u0633\u0627\u0644\u0629',
                                          onPressed: isSending || !hasText
                                              ? null
                                              : _submit,
                                          padding: EdgeInsets.zero,
                                          style: IconButton.styleFrom(
                                            backgroundColor: Colors.transparent,
                                            disabledBackgroundColor:
                                                Colors.transparent,
                                            overlayColor: Colors.white
                                                .withValues(alpha: .13),
                                            shape: const CircleBorder(),
                                          ),
                                          icon: isSending
                                              ? const SizedBox.square(
                                                  dimension: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
                                                      ),
                                                )
                                              : Opacity(
                                                  opacity: hasText ? 1 : .96,
                                                  child: CustomPaint(
                                                    size: const Size(
                                                      _arrowSize,
                                                      _arrowSize,
                                                    ),
                                                    painter: _PaperPlanePainter(
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Theme(
                                      data: theme.copyWith(
                                        hoverColor: Colors.transparent,
                                        focusColor: Colors.transparent,
                                      ),
                                      child: TextSelectionTheme(
                                        data: theme.textSelectionTheme.copyWith(
                                          cursorColor: scheme.primary,
                                          selectionColor: scheme.primary
                                              .withValues(alpha: .22),
                                          selectionHandleColor: scheme.primary,
                                        ),
                                        child: TextField(
                                          controller: controller,
                                          minLines: 1,
                                          maxLines: 4,
                                          cursorColor: scheme.primary,
                                          textDirection: TextDirection.rtl,
                                          textAlign: TextAlign.start,
                                          textInputAction: TextInputAction.send,
                                          onSubmitted: (_) => _submit(),
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(fontSize: 15),
                                          decoration: InputDecoration(
                                            hintText:
                                                '\u0627\u0643\u062a\u0628 \u0633\u0624\u0627\u0644\u0643 \u0647\u0646\u0627...',
                                            hintTextDirection:
                                                TextDirection.rtl,
                                            hintStyle: theme
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontSize: 15,
                                                  color: hintColor,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                            isDense: true,
                                            filled: true,
                                            fillColor: Colors.transparent,
                                            contentPadding: EdgeInsets.fromLTRB(
                                              4,
                                              12,
                                              rightPadding,
                                              12,
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MosqueImage extends StatelessWidget {
  const _MosqueImage({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: isDark
          ? const ColorFilter.matrix([
              -1, 0, 0, 0, 255, //
              0, -1, 0, 0, 255,
              0, 0, -1, 0, 255,
              0, 0, 0, 1, 0,
            ])
          // يحوّل خلفية الصورة البيج إلى أبيض ليندمج مع الحقل الأبيض
          : const ColorFilter.matrix([
              1.025, 0, 0, 0, 0, //
              0, 1.03, 0, 0, 0,
              0, 0, 1.045, 0, 0,
              0, 0, 0, 1, 0,
            ]),
      child: Image.asset(
        'assets/images/features/ai_assistant/send_image.jpeg',
        fit: BoxFit.cover,
        alignment: Alignment.bottomRight,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// أيقونة الطائرة الورقية البيضاء
class _PaperPlanePainter extends CustomPainter {
  const _PaperPlanePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);

    final path = Path()
      ..moveTo(p(.94, .06).dx, p(.94, .06).dy)
      ..lineTo(p(.06, .42).dx, p(.06, .42).dy)
      ..lineTo(p(.42, .58).dx, p(.42, .58).dy)
      ..lineTo(p(.58, .94).dx, p(.58, .94).dy)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .07
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PaperPlanePainter old) => old.color != color;
}

/// يرسم الحقل الأبيض + الأخضر المنساب (قطرة بذيل حاد) + الشريط النعناعي
///
/// الشكل مبني على نقاط مستخرجة من الصورة المرجعية بالبكسل (إحداثيات لارتفاع 48)
/// وتُوصَل بمنحنيات Catmull-Rom ناعمة، فتطابق الصورة بدل التقدير بالعين.
class _ComposerPainter extends CustomPainter {
  const _ComposerPainter({
    required this.height,
    required this.fieldColor,
    required this.tealTop,
    required this.tealBottom,
    required this.mint,
    required this.borderColor,
    required this.isDark,
  });

  final double height;
  final Color fieldColor;
  final Color tealTop;
  final Color tealBottom;
  final Color mint;
  final Color borderColor;
  final bool isDark;

  /// الارتفاع الذي أُخذت عليه الإحداثيات
  static const double _designH = 48;

  /// نصف قطر الجزء الأيسر المستدير (الأخضر من y=1.6 إلى y=45.6)
  static const double _tealRadius = 22;

  /// حافة الأخضر اليمنى: من الأعلى (مستقيمة أفقيًا) ثم انحناء محدّب ثم
  /// انسياب مقعّر إلى ذيل حاد عند القاع
  static const List<Offset> _tealEdge = [
    Offset(25.2, 1.6),
    Offset(32.0, 1.7),
    Offset(39.1, 3.2),
    Offset(43.9, 6.5),
    Offset(47.1, 9.7),
    Offset(49.3, 12.9),
    Offset(51.0, 16.2),
    Offset(52.3, 19.4),
    Offset(53.4, 22.7),
    Offset(54.35, 25.9),
    Offset(55.4, 29.1),
    Offset(56.7, 32.4),
    Offset(58.2, 35.6),
    Offset(60.5, 38.8),
    Offset(63.8, 42.1),
    Offset(68.0, 44.5),
    Offset(73.5, 45.6),
  ];

  /// الشريط النعناعي الهلالي: حافته الداخلية (توازي الأخضر مع فاصل أبيض رفيع)
  /// ويبدأ من أعلى الحافة
  static const List<Offset> _ribbonInner = [
    Offset(33.4, 1.7),
    Offset(40.5, 3.2),
    Offset(45.3, 6.5),
    Offset(48.5, 9.7),
    Offset(50.7, 12.9),
    Offset(52.4, 16.2),
    Offset(53.7, 19.4),
    Offset(54.8, 22.7),
    Offset(55.75, 25.9),
    Offset(56.8, 29.1),
    Offset(58.1, 32.4),
    Offset(59.6, 35.6),
    Offset(61.9, 38.8),
    Offset(65.2, 42.1),
    Offset(69.6, 44.5),
    Offset(75.0, 45.6),
  ];

  /// وحافته الخارجية: تتسع تدريجيًا من الأعلى ثم تنساب أفقيًا مع القاع وتتلاشى
  static const List<Offset> _ribbonOuter = [
    Offset(33.4, 1.7),
    Offset(42.0, 3.0),
    Offset(47.5, 6.3),
    Offset(51.0, 9.7),
    Offset(53.6, 12.9),
    Offset(55.6, 16.2),
    Offset(57.0, 19.4),
    Offset(58.5, 22.7),
    Offset(60.2, 25.9),
    Offset(62.0, 29.1),
    Offset(63.8, 32.4),
    Offset(66.2, 35.6),
    Offset(70.0, 38.8),
    Offset(76.5, 42.1),
    Offset(87.0, 45.0),
    Offset(100.0, 45.6),
  ];

  /// يرسم منحنى Catmull-Rom ناعمًا عبر النقاط (القلم يجب أن يكون عند أول نقطة)
  static void _spline(Path path, List<Offset> pts, double k) {
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : i + 1];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(
        c1.dx * k,
        c1.dy * k,
        c2.dx * k,
        c2.dy * k,
        p2.dx * k,
        p2.dy * k,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final H = size.height;
    final k = H / _designH;
    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(H / 2),
    );

    // الظل الناعم
    canvas.drawRRect(
      outer.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? .20 : .09)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // الحقل الأبيض
    canvas.drawRRect(outer, Paint()..color = fieldColor);

    canvas.save();
    canvas.clipRRect(outer);

    // 1) الشريط النعناعي الهلالي (خلف الأخضر)
    final ribbon = Path()
      ..moveTo(_ribbonOuter.first.dx * k, _ribbonOuter.first.dy * k);
    _spline(ribbon, _ribbonOuter, k);
    ribbon.lineTo(_ribbonInner.last.dx * k, _ribbonInner.last.dy * k);
    _spline(ribbon, _ribbonInner.reversed.toList(), k);
    ribbon.close();

    final ribbonRect = Rect.fromLTRB(33 * k, 1 * k, 100 * k, 46 * k);
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            mint.withValues(alpha: .14),
            mint.withValues(alpha: .32),
            mint.withValues(alpha: .70),
            mint.withValues(alpha: 0),
          ],
          stops: const [0, .5, .8, 1],
        ).createShader(ribbonRect),
    );

    // خط نعناعي رفيع على الحافة الخارجية للشريط
    final ribbonLine = Path()
      ..moveTo(_ribbonOuter.first.dx * k, _ribbonOuter.first.dy * k);
    _spline(ribbonLine, _ribbonOuter, k);
    canvas.drawPath(
      ribbonLine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            mint.withValues(alpha: .35),
            mint.withValues(alpha: .60),
            mint.withValues(alpha: .90),
            mint.withValues(alpha: 0),
          ],
          stops: const [0, .5, .8, 1],
        ).createShader(ribbonRect),
    );

    // 2) الأخضر الداكن: نصف دائرة يسارًا + حافة منحنية + ذيل حاد
    //    (الحلقة البيضاء الرفيعة حوله ناتجة من إحداثياته الداخلية)
    final first = _tealEdge.first;
    final last = _tealEdge.last;
    final teal = Path()..moveTo(first.dx * k, first.dy * k);
    _spline(teal, _tealEdge, k);
    teal
      ..lineTo(first.dx * k, last.dy * k)
      ..arcToPoint(
        Offset(first.dx * k, first.dy * k),
        radius: Radius.circular(_tealRadius * k),
        clockwise: true,
      )
      ..close();

    canvas.drawPath(
      teal,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tealTop, tealBottom],
        ).createShader(Rect.fromLTWH(0, 0, 76 * k, H)),
    );

    canvas.restore();

    // الحدود
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ComposerPainter old) =>
      old.height != height ||
      old.fieldColor != fieldColor ||
      old.tealTop != tealTop ||
      old.tealBottom != tealBottom ||
      old.mint != mint ||
      old.borderColor != borderColor ||
      old.isDark != isDark;
}