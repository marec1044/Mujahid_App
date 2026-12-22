import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/app_bootstrap.dart';
import '../../../../app/router/app_routes.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key, this.returnTo});

  final String? returnTo;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  late final Animation<double> _reveal = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0, 0.55, curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _logoOpacity = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0, 0.17, curve: Curves.easeOut),
  );
  late final Animation<double> _logoScale = Tween<double>(begin: 0.58, end: 1)
      .animate(
        CurvedAnimation(
          parent: _intro,
          curve: const Interval(0, 0.58, curve: Curves.easeOutBack),
        ),
      );
  late final Animation<double> _shimmer = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.68, 0.94, curve: Curves.easeInOut),
  );
  late final Animation<double> _nameOpacity = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.43, 0.7, curve: Curves.easeOut),
  );
  late final Animation<Offset> _nameOffset =
      Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _intro,
          curve: const Interval(0.43, 0.72, curve: Curves.easeOutCubic),
        ),
      );
  late final Animation<double> _taglineOpacity = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.58, 0.78, curve: Curves.easeOut),
  );
  late final Animation<double> _ruleWidth = Tween<double>(begin: 0, end: 42)
      .animate(
        CurvedAnimation(
          parent: _intro,
          curve: const Interval(0.66, 0.84, curve: Curves.easeOutCubic),
        ),
      );

  @override
  void initState() {
    super.initState();
    _intro.forward().whenComplete(_openHome);
  }

  Future<void> _openHome() async {
    await AppBootstrap.ready;
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      context.go(widget.returnTo ?? AppRoutes.home);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final markSize = (MediaQuery.sizeOf(context).shortestSide * 0.85)
        .clamp(280.0, 340.0)
        .toDouble();
    return Scaffold(
      backgroundColor: const Color(0xFF04110C),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF071A13), Color(0xFF04110C), Color(0xFF020805)],
            stops: [0, 0.57, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: markSize,
                    height: markSize,
                    child: AnimatedBuilder(
                      animation: _intro,
                      builder: (context, _) => ClipRect(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          heightFactor: _reveal.value,
                          child: SizedBox(
                            width: markSize * 0.93,
                            height: markSize * 0.93,
                            child: Opacity(
                              opacity: _logoOpacity.value,
                              child: Transform.scale(
                                scale: _logoScale.value,
                                child: ShaderMask(
                                  blendMode: BlendMode.srcATop,
                                  shaderCallback: (bounds) {
                                    final left =
                                        -bounds.width +
                                        (bounds.width * 2 * _shimmer.value);
                                    return const LinearGradient(
                                      colors: [
                                        Color(0x006CFFD4),
                                        Color(0x996CFFD4),
                                        Color(0x006CFFD4),
                                      ],
                                      stops: [0, 0.5, 1],
                                    ).createShader(
                                      Rect.fromLTWH(
                                        left,
                                        0,
                                        bounds.width,
                                        bounds.height,
                                      ),
                                    );
                                  },
                                  child: SvgPicture.asset(
                                    AppAssets.logoRiver,
                                    width: markSize * 0.93,
                                    height: markSize * 0.93,
                                    semanticsLabel: 'شعار مُجاهد',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FadeTransition(
                    opacity: _nameOpacity,
                    child: SlideTransition(
                      position: _nameOffset,
                      child: Column(
                        children: [
                          Text(
                            'مُجاهد',
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: Color(0xFFF3F7F4),
                            ),
                          ),
                          const SizedBox(height: 12),
                          AnimatedBuilder(
                            animation: _ruleWidth,
                            builder: (context, _) => Container(
                              width: _ruleWidth.value,
                              height: 1.5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: const Color(0xFF12B982),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18, top: 8),
                  child: FadeTransition(
                    opacity: _taglineOpacity,
                    child: const Text(
                      'جاهِد نفسك، وارتقِ بها',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 13,
                        color: Color(0xFF9CB7AA),
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
