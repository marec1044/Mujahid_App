import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:vibration/vibration.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../data/cached_qibla_location.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key});

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  static const _qiblaChannel = MethodChannel('com.example.mujahid/qibla');
  StreamSubscription<CompassEvent>? _compassSubscription;
  final AudioPlayer _alignmentPlayer = AudioPlayer();
  double? _heading;
  double? _qiblaBearing;
  bool _loadingLocation = true;
  String? _locationError;
  bool _compassUnavailable = false;
  bool _aligned = false;
  String? _locationStatus;
  double _magneticDeclination = 0;
  int _declinationRequest = 0;

  @override
  void initState() {
    super.initState();
    _listenToCompass();
    _loadLocation();
  }

  void _listenToCompass() {
    _compassSubscription = FlutterCompass.events?.listen(
      (event) {
        if (!mounted) return;
        final value = event.heading;
        setState(() {
          _heading = value == null ? null : _normalize(value);
          _compassUnavailable = value == null;
        });
        _updateAlignment();
      },
      onError: (_) {
        if (mounted) setState(() => _compassUnavailable = true);
      },
    );
    if (_compassSubscription == null) _compassUnavailable = true;
  }

  Future<void> _loadLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationError = null;
    });
    var hasUsableLocation = false;
    try {
      final cached = await CachedQiblaLocation.load();
      if (cached != null && cached.isRecent()) {
        _applyQiblaLocation(
          cached,
          status: 'تم الحساب من آخر موقع محفوظ دون إنترنت',
        );
        hasUsableLocation = true;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const _LocationProblem(
          'اسمحي للتطبيق بالوصول إلى موقعك لتحديد القبلة.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        throw const _LocationProblem(
          'إذن الموقع مرفوض نهائيًا. افتحي إعدادات التطبيق للسماح به.',
        );
      }

      Position? lastKnown;
      try {
        lastKnown = await Geolocator.getLastKnownPosition();
      } catch (_) {
        // The persistent local cache below still works if the plugin has none.
      }
      if (lastKnown != null) {
        final lastKnownLocation = CachedQiblaLocation(
          latitude: lastKnown.latitude,
          longitude: lastKnown.longitude,
          updatedAt: lastKnown.timestamp,
        );
        if (lastKnownLocation.isRecent() &&
            (!hasUsableLocation ||
                (cached != null &&
                    lastKnownLocation.updatedAt.isAfter(cached.updatedAt)))) {
          _applyQiblaLocation(
            lastKnownLocation,
            status: 'تم الحساب من آخر موقع محفوظ دون إنترنت',
          );
          hasUsableLocation = true;
          await CachedQiblaLocation.save(
            latitude: lastKnown.latitude,
            longitude: lastKnown.longitude,
            updatedAt: lastKnown.timestamp,
          );
        }
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (hasUsableLocation) {
          if (mounted) {
            setState(() {
              _loadingLocation = false;
              _locationStatus = 'فعّلي GPS لتحديث الموقع الحالي';
            });
          }
          return;
        }
        throw const _LocationProblem(
          'خدمة GPS مغلقة ولا يوجد موقع حديث محفوظ.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        ),
      );
      final currentLocation = CachedQiblaLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        updatedAt: position.timestamp,
      );
      await CachedQiblaLocation.save(
        latitude: position.latitude,
        longitude: position.longitude,
        updatedAt: position.timestamp,
      );
      _applyQiblaLocation(currentLocation);
    } on _LocationProblem catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = hasUsableLocation ? null : error.message;
        _locationStatus = hasUsableLocation
            ? 'الاتجاه محسوب دون إنترنت من آخر موقع محفوظ'
            : null;
        _loadingLocation = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locationError = hasUsableLocation
            ? null
            : 'تعذر الحصول على موقع GPS. يلزم إذن الموقع وتفعيل خدمة GPS.';
        _locationStatus = hasUsableLocation
            ? 'الاتجاه محسوب دون إنترنت من آخر موقع محفوظ'
            : null;
        _loadingLocation = false;
      });
    }
  }

  void _applyQiblaLocation(CachedQiblaLocation location, {String? status}) {
    if (!mounted) return;
    setState(() {
      _qiblaBearing = _normalize(location.bearing);
      _loadingLocation = false;
      _locationError = null;
      _locationStatus = status;
    });
    unawaited(_loadMagneticDeclination(location));
    _updateAlignment();
  }

  Future<void> _loadMagneticDeclination(CachedQiblaLocation location) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final request = ++_declinationRequest;
    try {
      final declination = await _qiblaChannel
          .invokeMethod<double>('magneticDeclination', {
            'latitude': location.latitude,
            'longitude': location.longitude,
            'timeMillis': DateTime.now().millisecondsSinceEpoch,
          });
      if (!mounted || request != _declinationRequest || declination == null) {
        return;
      }
      setState(() => _magneticDeclination = declination);
      _updateAlignment();
    } catch (_) {
      // Keep the compass usable if declination correction is unavailable.
    }
  }

  double? get _trueHeading => _heading == null
      ? null
      : _normalize(
          _heading! +
              (defaultTargetPlatform == TargetPlatform.android
                  ? _magneticDeclination
                  : 0),
        );

  Future<void> _requestLocationAgain() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
      return;
    }
    await _loadLocation();
  }

  double _normalize(double degrees) => (degrees % 360 + 360) % 360;

  double? get _turnDelta {
    final heading = _trueHeading;
    if (heading == null || _qiblaBearing == null) return null;
    return ((_qiblaBearing! - heading + 540) % 360) - 180;
  }

  void _updateAlignment() {
    final delta = _turnDelta;
    final wasAligned = _aligned;
    final nowAligned = delta != null && delta.abs() <= (wasAligned ? 8 : 5);
    if (nowAligned == wasAligned || !mounted) return;
    setState(() => _aligned = nowAligned);
    if (nowAligned) {
      unawaited(_playAlignmentSound());
      unawaited(_vibrateOnAlignment());
    }
  }

  Future<void> _vibrateOnAlignment() async {
    try {
      await Vibration.vibrate(duration: 120, amplitude: 180);
    } catch (_) {
      // Audio confirmation still plays if this device has no vibrator.
    }
  }

  Future<void> _playAlignmentSound() async {
    try {
      await _alignmentPlayer.stop();
      await _alignmentPlayer.play(
        AssetSource('audio/qibla_aligned.wav'),
        volume: .22,
      );
    } catch (_) {
      // Keep Qibla guidance usable even when audio playback is unavailable.
    }
  }

  String get _guidance {
    final delta = _turnDelta;
    if (delta == null) return 'جار تحديد اتجاه القبلة';
    if (_aligned) return 'تم تحديد اتجاه القبلة';
    if (delta.abs() <= 30) {
      return delta > 0 ? 'اتجهي يمينًا قليلًا' : 'اتجهي يسارًا قليلًا';
    }
    return delta > 0 ? 'استديري إلى اليمين' : 'استديري إلى اليسار';
  }

  IconData get _guidanceIcon => Icons.notifications_active_rounded;

  @override
  void dispose() {
    _compassSubscription?.cancel();
    unawaited(_alignmentPlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).copyWith(
      textTheme: Theme.of(
        context,
      ).textTheme.apply(fontFamily: 'IBMPlexSansArabic'),
      colorScheme: Theme.of(context).colorScheme.copyWith(
        onSurface: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.darkText,
        onSurfaceVariant: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.secondaryText,
      ),
    );
    final isDark = theme.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final compassSize = math.min(width - 44, 330.0);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: null,
        onDestinationSelected: (destination) {
          final location = switch (destination) {
            MujahidDestination.home => AppRoutes.home,
            MujahidDestination.settings => AppRoutes.settings,
            MujahidDestination.prayer => AppRoutes.prayer,
            MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
            MujahidDestination.ai => AppRoutes.aiAssistant,
            MujahidDestination.quran => AppRoutes.quran,
          };
          appNavigate(context, location);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _hero(theme, isDark)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: 4),
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: SizedBox(
                        key: ValueKey(
                          _heading != null && _qiblaBearing != null,
                        ),
                        width: compassSize,
                        height: compassSize,
                        child: CustomPaint(
                          painter: _CompassPainter(
                            heading: _trueHeading ?? 0,
                            qiblaBearing: _qiblaBearing ?? 0,
                            palette: _CompassPalette.fromTheme(theme),
                          ),
                          child: Semantics(
                            label: 'بوصلة القبلة، $_guidance',
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _guidanceCard(theme),
                  if (_aligned &&
                      !_loadingLocation &&
                      !_compassUnavailable) ...[
                    const SizedBox(height: 12),
                    _successCard(theme),
                  ],
                  if (_locationError != null) ...[
                    const SizedBox(height: 12),
                    _permissionCard(theme),
                  ],
                  if (_compassUnavailable) ...[
                    const SizedBox(height: 10),
                    Text(
                      'حساس البوصلة غير متاح في هذا الجهاز. جرّبي تدوير الهاتف أو أزيلي الغطاء المغناطيسي.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(ThemeData theme, bool isDark) => SizedBox(
    height: 292,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            AppColors.primary.withValues(alpha: isDark ? .18 : 0),
            BlendMode.srcATop,
          ),
          child: Image.asset(
            'assets/images/features/qibla/haram_header.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                ColoredBox(color: isDark ? AppColors.primary : AppColors.white),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                isDark ? AppColors.primary : AppColors.white,
              ],
              stops: const [0, .92],
            ),
          ),
        ),
        CustomPaint(
          painter: _MihrabFramePainter(
            color: AppColors.gold.withValues(alpha: isDark ? .80 : .68),
          ),
        ),
        Positioned(
          top: 5,
          right: 8,
          child: IconButton(
            tooltip: 'رجوع',
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.home);
              }
            },
            icon: const Directionality(
              textDirection: TextDirection.rtl,
              child: Icon(Icons.arrow_back_rounded, color: AppColors.white),
            ),
          ),
        ),
        Positioned(
          top: 23,
          left: 58,
          right: 58,
          child: Text(
            'القبلة',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.white,
              shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8)],
            ),
          ),
        ),
        Positioned(top: 76, left: 48, right: 48, child: _locationCard(theme)),
      ],
    ),
  );

  Widget _locationCard(ThemeData theme) => _card(
    theme,
    Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color:
                (theme.brightness == Brightness.dark
                        ? AppColors.gold
                        : AppColors.primary)
                    .withValues(alpha: .12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.location_on_rounded,
            color: theme.brightness == Brightness.dark
                ? AppColors.gold
                : AppColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'موقعك الحالي',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _loadingLocation
                    ? 'جار تحديد الموقع تلقائيًا…'
                    : _locationError == null
                    ? _locationStatus ?? 'تم تحديد موقعك دون الحاجة للإنترنت'
                    : 'نحتاج إذن الموقع',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (_loadingLocation)
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (_qiblaBearing != null)
          Icon(
            Icons.check_circle_rounded,
            color: theme.brightness == Brightness.dark
                ? AppColors.gold
                : AppColors.primary,
          ),
      ],
    ),
  );

  Widget _guidanceCard(ThemeData theme) {
    final aligned = _aligned;
    final accent = theme.brightness == Brightness.dark
        ? AppColors.gold
        : (aligned ? AppColors.primary : AppColors.gold);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? AppColors.cardTeal
            : AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: .55)),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: .05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_guidanceIcon, color: accent, size: 29),
          const SizedBox(width: 12),
          Flexible(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                _guidance,
                key: ValueKey(_guidance),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _successCard(ThemeData theme) => _card(
    theme,
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.check_circle_rounded,
          color: theme.brightness == Brightness.dark
              ? AppColors.gold
              : AppColors.primary,
          size: 25,
        ),
        const SizedBox(width: 9),
        Text(
          'تم تحديد اتجاه القبلة',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  Widget _permissionCard(ThemeData theme) => _card(
    theme,
    Column(
      children: [
        Text(
          _locationError!,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _requestLocationAgain,
          icon: const Icon(Icons.my_location_rounded),
          label: const Text('السماح بتحديد الموقع'),
        ),
      ],
    ),
  );

  Widget _card(ThemeData theme, Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    decoration: BoxDecoration(
      color: theme.brightness == Brightness.dark
          ? AppColors.cardTeal
          : AppColors.white,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: .65),
      ),
      boxShadow: [
        BoxShadow(
          color: theme.colorScheme.shadow.withValues(alpha: .055),
          blurRadius: 15,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: child,
  );
}

class _LocationProblem implements Exception {
  const _LocationProblem(this.message);
  final String message;
}

class _CompassPalette {
  const _CompassPalette({
    required this.ink,
    required this.gold,
    required this.face,
    required this.subtle,
  });
  final Color ink;
  final Color gold;
  final Color face;
  final Color subtle;

  factory _CompassPalette.fromTheme(ThemeData theme) => _CompassPalette(
    ink: theme.brightness == Brightness.dark
        ? AppColors.gold
        : AppColors.primary,
    gold: AppColors.gold,
    face: theme.brightness == Brightness.dark
        ? AppColors.cardTeal
        : AppColors.white,
    subtle: theme.colorScheme.onSurface.withValues(alpha: .055),
  );
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter({
    required this.heading,
    required this.qiblaBearing,
    required this.palette,
  });
  final double heading;
  final double qiblaBearing;
  final _CompassPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final fill = Paint()..color = palette.face;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: .14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(center.translate(0, 5), radius, shadow);
    canvas.drawCircle(center, radius, fill);
    canvas.drawCircle(
      center,
      radius - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = palette.gold,
    );
    canvas.drawCircle(
      center,
      radius - 10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = palette.ink,
    );
    canvas.drawCircle(
      center,
      radius - 18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = palette.gold.withValues(alpha: .8),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-heading * math.pi / 180);
    final dialRadius = radius - 25;

    final motif = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = palette.subtle;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final point = Offset(math.cos(angle) * 50, math.sin(angle) * 50);
      canvas.drawCircle(point, 27, motif);
    }
    canvas.drawCircle(Offset.zero, 61, motif);
    canvas.drawCircle(Offset.zero, 41, motif);

    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30 - math.pi / 2;
      final major = i % 5 == 0;
      tick
        ..color = major
            ? palette.ink.withValues(alpha: .8)
            : palette.ink.withValues(alpha: .46)
        ..strokeWidth = major ? 2 : 1;
      final inner = dialRadius - (major ? 17 : 9);
      canvas.drawLine(
        Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        Offset(math.cos(angle) * dialRadius, math.sin(angle) * dialRadius),
        tick,
      );
    }

    _drawDirection(canvas, 'N', Offset(0, -dialRadius + 31), palette.ink, true);
    _drawDirection(canvas, 'E', Offset(dialRadius - 29, 0), palette.ink, false);
    _drawDirection(canvas, 'S', Offset(0, dialRadius - 29), palette.ink, false);
    _drawDirection(
      canvas,
      'W',
      Offset(-dialRadius + 29, 0),
      palette.ink,
      false,
    );

    final bearing = qiblaBearing * math.pi / 180 - math.pi / 2;
    final kaabaPoint = Offset(math.cos(bearing) * 87, math.sin(bearing) * 87);
    _drawKaaba(canvas, kaabaPoint, palette.gold);

    // The green and gold needle always points to the true Qibla bearing.
    canvas.save();
    canvas.rotate(bearing + math.pi / 2);
    final greenNeedle = Path()
      ..moveTo(0, -radius * .39)
      ..lineTo(-9, 4)
      ..lineTo(0, 0)
      ..lineTo(9, 4)
      ..close();
    canvas.drawPath(greenNeedle, Paint()..color = palette.ink);
    final goldNeedle = Path()
      ..moveTo(0, radius * .39)
      ..lineTo(-9, -4)
      ..lineTo(0, 0)
      ..lineTo(9, -4)
      ..close();
    canvas.drawPath(goldNeedle, Paint()..color = palette.gold);
    canvas.restore();

    canvas.drawCircle(Offset.zero, 13, Paint()..color = palette.gold);
    canvas.drawCircle(Offset.zero, 8, Paint()..color = palette.face);
    canvas.drawCircle(Offset.zero, 4, Paint()..color = palette.ink);
    canvas.restore();
  }

  void _drawDirection(
    Canvas canvas,
    String label,
    Offset position,
    Color color,
    bool north,
  ) {
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: north ? palette.ink : color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
    if (north) {
      final p = Path()
        ..moveTo(position.dx, position.dy - 16)
        ..lineTo(position.dx - 5, position.dy - 8)
        ..lineTo(position.dx + 5, position.dy - 8)
        ..close();
      canvas.drawPath(p, Paint()..color = palette.gold);
    }
  }

  void _drawKaaba(Canvas canvas, Offset center, Color gold) {
    final body = Path()
      ..moveTo(center.dx - 9, center.dy - 7)
      ..lineTo(center.dx + 1, center.dy - 12)
      ..lineTo(center.dx + 10, center.dy - 7)
      ..lineTo(center.dx + 10, center.dy + 7)
      ..lineTo(center.dx, center.dy + 12)
      ..lineTo(center.dx - 9, center.dy + 7)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF102626));
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = gold,
    );
    canvas.drawLine(
      Offset(center.dx - 9, center.dy - 1),
      Offset(center.dx + 10, center.dy - 1),
      Paint()
        ..strokeWidth = 2.5
        ..color = gold,
    );
    canvas.drawLine(
      Offset(center.dx + 1, center.dy - 12),
      Offset(center.dx + 1, center.dy + 12),
      Paint()
        ..strokeWidth = .8
        ..color = gold,
    );
  }

  @override
  bool shouldRepaint(covariant _CompassPainter oldDelegate) =>
      oldDelegate.heading != heading ||
      oldDelegate.qiblaBearing != qiblaBearing ||
      oldDelegate.palette != palette;
}

class _MihrabFramePainter extends CustomPainter {
  const _MihrabFramePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    Path arch(double inset) => Path()
      ..moveTo(size.width * (.08 + inset), size.height * .98)
      ..lineTo(size.width * (.08 + inset), size.height * .38)
      ..cubicTo(
        size.width * (.08 + inset),
        size.height * .27,
        size.width * .19,
        size.height * .23,
        size.width * .30,
        size.height * .23,
      )
      ..cubicTo(
        size.width * .41,
        size.height * .23,
        size.width * .44,
        size.height * .12,
        size.width * .50,
        size.height * .035,
      )
      ..cubicTo(
        size.width * .56,
        size.height * .12,
        size.width * .59,
        size.height * .23,
        size.width * .70,
        size.height * .23,
      )
      ..cubicTo(
        size.width * .81,
        size.height * .23,
        size.width * (.92 - inset),
        size.height * .27,
        size.width * (.92 - inset),
        size.height * .38,
      )
      ..lineTo(size.width * (.92 - inset), size.height * .98);

    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = color;
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: color.a * .48);
    canvas.drawPath(arch(0), outerPaint);
    canvas.drawPath(arch(.025), innerPaint);

    final ornamentPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color.withValues(alpha: color.a * .75);
    for (final side in [.14, .86]) {
      final center = Offset(size.width * side, size.height * .43);
      final diamond = Path()
        ..moveTo(center.dx, center.dy - 6)
        ..lineTo(center.dx + 4, center.dy)
        ..lineTo(center.dx, center.dy + 6)
        ..lineTo(center.dx - 4, center.dy)
        ..close();
      canvas.drawPath(diamond, ornamentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MihrabFramePainter oldDelegate) =>
      oldDelegate.color != color;
}
