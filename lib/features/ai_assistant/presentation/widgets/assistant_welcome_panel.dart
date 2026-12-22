import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'assistant_suggestion_chip.dart';

/// ألوان حقل الكتابة (لتتطابق معها الخلفية)
const Color _kComposerTeal = Color(0xFF1F6F66);
const Color _kComposerMint = Color(0xFFBFD9D0);

class AssistantWelcomePanel extends StatelessWidget {
  const AssistantWelcomePanel({super.key, required this.onSuggestionSelected});

  final ValueChanged<String> onSuggestionSelected;

  static const _suggestions = [
    'اشرح لي معنى آيةٍ بلغة سهلة، واذكر مصادر التفسير.',
    'كيف أتحقق من صحة حديث وأعرف موضع تخريجه؟',
    'ما شروط زكاة المال، وما المعلومات اللازمة لحسابها؟',
    'أريد فهم مسألة دينية؛ اسألني عمّا يلزم قبل الإجابة.',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 530;
        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(20, compact ? 6 : 22, 20, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - (compact ? 22 : 34)).clamp(
                0,
                double.infinity,
              ),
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

/// خلفية «حرير متدفق» هادئة: أشرطة حريرية ملتفّة بحواف ناعمة جدًا وشفافية
/// منخفضة، بألوان حقل الكتابة نفسها، تتحرك ببطء وتذوب في لون الصفحة، مع نقش
/// هندسي إسلامي (نجمة ثمانية) خافت جدًا يعطي هوية دون أن يُتعب العين.
///
/// كل الحركة دورية تمامًا (مضاعفات صحيحة للطور)، فتُعاد الدورة بلا أي قفزة.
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
      // دورة كاملة بطيئة جدًا (أسرع مكوّن يكمل دورتين خلالها)
      duration: const Duration(seconds: 60),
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
      final size = math
          .min(
            constraints.maxHeight * .34,
            MediaQuery.sizeOf(context).height * .35,
          )
          .toDouble();

      final baseColor = isDark ? scheme.surface : const Color(0xFFFFFEF9);
      final fadeColor = isDark ? scheme.surface : Colors.white;
      final highlightColor = isDark
          ? const Color(0xFF8FD3C4)
          : const Color(0xFFFFFFFF);
      // في الوضع الفاتح: ألوان مشتقة من أخضر ونعناعي حقل الكتابة نفسيهما
      final sage = isDark
          ? Color.lerp(scheme.primary, const Color(0xFF2D8B7D), .42)!
          : Color.lerp(_kComposerTeal, Colors.white, .55)!;
      final turquoise = isDark
          ? Color.lerp(scheme.primary, const Color(0xFF2C9991), .48)!
          : Color.lerp(_kComposerTeal, Colors.white, .40)!;
      final deepGreen = isDark
          ? scheme.primary
          : Color.lerp(_kComposerTeal, Colors.white, .30)!;
      final mint = isDark ? turquoise : _kComposerMint;
      final patternColor = isDark
          ? const Color(0xFFBFE6DD).withValues(alpha: .09)
          : _kComposerTeal.withValues(alpha: .09);

      // من الخلف إلى الأمام (قيم الشفافية خفيفة عمدًا لتندمج مع الصفحة)
      final layers = <_SilkLayer>[
        // شريط نعناعي فاتح علوي
        _SilkLayer(
          color: mint,
          opacity: isDark ? .09 : .30,
          baseY: .20,
          amp: .08,
          amp2: .035,
          f1: 1.35,
          f2: 2.6,
          thickness: .20,
          tf: 1.2,
          s1: 2,
          s2: -1,
          s3: 1,
          p1: .9,
          p2: 3.4,
          p3: 1.6,
        ),
        // شريط أخضر مريمي كبير
        _SilkLayer(
          color: sage,
          opacity: isDark ? .12 : .22,
          baseY: .31,
          amp: .10,
          amp2: .05,
          f1: .9,
          f2: 1.7,
          thickness: .34,
          tf: 1.3,
          s1: 1,
          s2: 2,
          s3: 1,
          p1: .3,
          p2: 1.9,
          p3: .6,
        ),
        // شريط فيروزي
        _SilkLayer(
          color: turquoise,
          opacity: isDark ? .11 : .20,
          baseY: .45,
          amp: .12,
          amp2: .05,
          f1: 1.15,
          f2: 2.1,
          thickness: .30,
          tf: 1.7,
          s1: -1,
          s2: 2,
          s3: 1,
          p1: 2.4,
          p2: .8,
          p3: 3.1,
        ),
        // شريط أخضر سفلي
        _SilkLayer(
          color: deepGreen,
          opacity: isDark ? .09 : .17,
          baseY: .56,
          amp: .09,
          amp2: .04,
          f1: 1.0,
          f2: 2.3,
          thickness: .26,
          tf: 1.1,
          s1: 1,
          s2: 1,
          s3: -1,
          p1: 5.0,
          p2: .2,
          p3: 2.2,
        ),
      ];

      // بقع ضوء ناعمة تنساب خلف الأشرطة كالسحاب
      final orbs = <_SilkOrb>[
        _SilkOrb(
          color: turquoise,
          opacity: isDark ? .10 : .13,
          x: .16,
          y: .30,
          ax: .10,
          ay: .12,
          radius: .55,
          sx: 1,
          sy: 2,
          p: .5,
        ),
        _SilkOrb(
          color: sage,
          opacity: isDark ? .09 : .12,
          x: .84,
          y: .38,
          ax: .09,
          ay: .14,
          radius: .60,
          sx: 2,
          sy: 1,
          p: 2.6,
        ),
        _SilkOrb(
          color: mint,
          opacity: isDark ? .06 : .26,
          x: .50,
          y: .62,
          ax: .16,
          ay: .08,
          radius: .50,
          sx: 1,
          sy: 1,
          p: 4.1,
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
                                alpha: isDark ? .08 : .03,
                              ),
                              baseColor,
                            ),
                            Color.alphaBlend(
                              scheme.primary.withValues(
                                alpha: isDark ? .04 : .015,
                              ),
                              baseColor,
                            ),
                            fadeColor,
                          ],
                          stops: const [0, .5, 1],
                        ),
                      ),
                    ),
                    CustomPaint(
                      painter: _SilkPainter(
                        animation: _reduceMotion == true ? null : _controller,
                        staticProgress: .21,
                        layers: layers,
                        orbs: orbs,
                        fadeColor: fadeColor,
                        highlightColor: highlightColor,
                      ),
                      willChange: _reduceMotion != true,
                    ),
                    // نقش النجمة الثمانية: ثابت وخافت جدًا، يتلاشى نحو الأسفل والأطراف
                    ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) => RadialGradient(
                        center: Alignment.topCenter,
                        radius: 1.15,
                        colors: [
                          Colors.white,
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [.15, 1],
                      ).createShader(rect),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _GeometryPainter(color: patternColor),
                        ),
                      ),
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

/// شريط حريري: خطّان متموّجان (علوي وسفلي) يتغيّر الفراغ بينهما فيبدو كقماش ملتف.
/// كل سرعات الزمن (s1, s2, s3) أعداد صحيحة ليبقى التكرار سلسًا.
class _SilkLayer {
  const _SilkLayer({
    required this.color,
    required this.opacity,
    required this.baseY,
    required this.amp,
    required this.amp2,
    required this.f1,
    required this.f2,
    required this.thickness,
    required this.tf,
    required this.s1,
    required this.s2,
    required this.s3,
    required this.p1,
    required this.p2,
    required this.p3,
  });

  final Color color;
  final double opacity;

  /// موضع المركز كنسبة من الارتفاع
  final double baseY;

  /// سعة الموجتين الرئيسيتين (نسبة من الارتفاع)
  final double amp;
  final double amp2;

  /// تردد الموجتين على العرض
  final double f1;
  final double f2;

  /// سماكة الشريط (نسبة من الارتفاع) وتردد تغيّرها على العرض
  final double thickness;
  final double tf;

  /// سرعة الزمن لكل مكوّن (عدد صحيح، يمكن أن يكون سالبًا لعكس الاتجاه)
  final int s1;
  final int s2;
  final int s3;

  /// أطوار ابتدائية
  final double p1;
  final double p2;
  final double p3;
}

/// بقعة ضوء دائرية ناعمة تتحرك حركة بيضاوية بطيئة.
class _SilkOrb {
  const _SilkOrb({
    required this.color,
    required this.opacity,
    required this.x,
    required this.y,
    required this.ax,
    required this.ay,
    required this.radius,
    required this.sx,
    required this.sy,
    required this.p,
  });

  final Color color;
  final double opacity;
  final double x;
  final double y;
  final double ax;
  final double ay;

  /// نصف القطر كنسبة من العرض
  final double radius;
  final int sx;
  final int sy;
  final double p;
}

class _SilkPainter extends CustomPainter {
  _SilkPainter({
    required this.animation,
    required this.staticProgress,
    required this.layers,
    required this.orbs,
    required this.fadeColor,
    required this.highlightColor,
  }) : super(repaint: animation);

  final Animation<double>? animation;
  final double staticProgress;
  final List<_SilkLayer> layers;
  final List<_SilkOrb> orbs;
  final Color fadeColor;
  final Color highlightColor;

  static const int _segments = 36;

  /// نقاط خط على الشريط. edge: -.5 الحافة العلوية، 0 المركز، .5 السفلية
  static List<Offset> _line(
    Size size,
    _SilkLayer l,
    double phase,
    double edge,
    double thicknessScale,
  ) {
    final w = size.width;
    final h = size.height;
    final points = <Offset>[];
    for (var j = 0; j <= _segments; j++) {
      final x = -w * .1 + w * 1.2 * j / _segments;
      final ux = x / w;
      final center =
          h * l.baseY +
          h * l.amp * math.sin(2 * math.pi * l.f1 * ux + phase * l.s1 + l.p1) +
          h * l.amp2 * math.sin(2 * math.pi * l.f2 * ux + phase * l.s2 + l.p2);
      final thick =
          h *
          l.thickness *
          thicknessScale *
          (.58 + .42 * math.sin(2 * math.pi * l.tf * ux + phase * l.s3 + l.p3));
      points.add(Offset(x, center + thick * edge));
    }
    return points;
  }

  /// يوصل النقاط بمنحنيات ناعمة (القلم يجب أن يكون عند أول نقطة)
  static void _curveAlong(Path path, List<Offset> pts) {
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = Offset(
        (pts[i].dx + pts[i + 1].dx) / 2,
        (pts[i].dy + pts[i + 1].dy) / 2,
      );
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
  }

  static Path _closedBand(List<Offset> top, List<Offset> bottom) {
    final path = Path()..moveTo(top.first.dx, top.first.dy);
    _curveAlong(path, top);
    path.lineTo(bottom.last.dx, bottom.last.dy);
    _curveAlong(path, bottom.reversed.toList());
    path.close();
    return path;
  }

  /// تدرّج أفقي يتلاشى عند الأطراف ويلمع في الوسط ويتحرك مع الزمن
  Shader _bandShader(Size size, Color color, double alpha, double drift) {
    final w = size.width;
    return ui.Gradient.linear(
      Offset(-w * .25 + drift, 0),
      Offset(w * 1.25 + drift, 0),
      [
        color.withValues(alpha: 0),
        color.withValues(alpha: alpha * .85),
        Color.lerp(color, highlightColor, .5)!.withValues(alpha: alpha),
        color.withValues(alpha: alpha * .8),
        color.withValues(alpha: 0),
      ],
      const [0, .25, .5, .75, 1],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final progress = animation?.value ?? staticProgress;
    final phase = progress * math.pi * 2;
    final w = size.width;
    final h = size.height;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // 1) بقع الضوء الناعمة (سحاب)
    for (final orb in orbs) {
      final c = Offset(
        w * (orb.x + orb.ax * math.sin(phase * orb.sx + orb.p)),
        h * (orb.y + orb.ay * math.cos(phase * orb.sy + orb.p * 1.7)),
      );
      final r = w * orb.radius;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r,
            [
              orb.color.withValues(alpha: orb.opacity),
              orb.color.withValues(alpha: orb.opacity * .4),
              orb.color.withValues(alpha: 0),
            ],
            const [0, .45, 1],
          ),
      );
    }

    // 2) الأشرطة الحريرية
    for (final l in layers) {
      final drift = math.sin(phase + l.p1) * w * .12;

      // ثلاث طبقات متراكبة (واسعة فمتوسطة فالجسم): تذيب حواف الشريط
      // فلا يظهر له حدّ واضح، بدون أي تمويه مكلف
      for (final pass in const [(2.4, .22), (1.5, .35), (1.0, .60)]) {
        final scale = pass.$1;
        final band = _closedBand(
          _line(size, l, phase, -.5, scale),
          _line(size, l, phase, .5, scale),
        );
        canvas.drawPath(
          band,
          Paint()
            ..shader = _bandShader(size, l.color, l.opacity * pass.$2, drift),
        );
      }

      // لمعة حريرية رفيعة وخافتة قرب الحافة العلوية
      final sheenPts = _line(size, l, phase, -.2, 1);
      final sheen = Path()..moveTo(sheenPts.first.dx, sheenPts.first.dy);
      _curveAlong(sheen, sheenPts);
      final sheenAlpha = (l.opacity * .8).clamp(0.0, .22);
      canvas.drawPath(
        sheen,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            Offset(-w * .25 + drift, 0),
            Offset(w * 1.25 + drift, 0),
            [
              highlightColor.withValues(alpha: 0),
              highlightColor.withValues(alpha: sheenAlpha),
              highlightColor.withValues(alpha: 0),
            ],
            const [0, .5, 1],
          ),
      );
    }

    // 3) تلاشي سفلي نحو لون الصفحة
    final fadeStart = h * .56;
    canvas.drawRect(
      Rect.fromLTRB(0, fadeStart, w, h),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, fadeStart),
          Offset(0, h),
          [fadeColor.withValues(alpha: 0), fadeColor],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SilkPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.staticProgress != staticProgress ||
      oldDelegate.layers != layers ||
      oldDelegate.orbs != orbs ||
      oldDelegate.fadeColor != fadeColor ||
      oldDelegate.highlightColor != highlightColor;
}

/// نقش إسلامي هندسي: شبكة من النجوم الثمانية (مربعان متداخلان بزاوية 45°)
/// تتخللها معيّنات صغيرة. ثابت، ويُرسم مرة واحدة داخل RepaintBoundary.
class _GeometryPainter extends CustomPainter {
  const _GeometryPainter({required this.color});

  final Color color;

  static const double _tile = 46;

  static void _square(Path path, Offset c, double r, double rotation) {
    for (var i = 0; i < 4; i++) {
      final a = rotation + i * math.pi / 2;
      final x = c.dx + r * math.cos(a);
      final y = c.dy + r * math.sin(a);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = Path();
    final cols = (size.width / _tile).ceil() + 3;
    final rows = (size.height / _tile).ceil() + 2;
    final startX = size.width / 2 - (cols ~/ 2) * _tile;

    for (var i = 0; i < cols; i++) {
      for (var j = 0; j < rows; j++) {
        final c = Offset(startX + i * _tile, _tile * .5 + j * _tile);
        _square(path, c, _tile * .40, math.pi / 4);
        _square(path, c, _tile * .40, 0);
        _square(path, c + const Offset(_tile / 2, _tile / 2), _tile * .17, 0);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _GeometryPainter oldDelegate) =>
      oldDelegate.color != color;
}
