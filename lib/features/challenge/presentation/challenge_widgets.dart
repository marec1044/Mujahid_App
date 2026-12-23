import 'package:flutter/material.dart';

import '../../../../app/app_assets.dart';
import '../../../shared/navigation/app_back_navigation.dart';

/// Visual language mirrored from Journey's presentation layer.
///
/// Journey's palette constants and widgets are feature-private, so Challenge
/// keeps local equivalents instead of importing across features. The values
/// below intentionally match Journey's spacing, radii, typography and dark
/// surfaces without touching Journey code.
const double kChallengeMaxContentWidth = 720;

const Color _darkSurface = Color(0xFF171F1F);
const Color _darkSurfaceRaised = Color(0xFF1E2828);
const Color _darkBorder = Color(0xFF2C3837);
const Color _darkText = Color(0xFFF2F6F5);
const Color _darkSecondaryText = Color(0xFFB4C2BE);
const Color _darkMutedText = Color(0xFF8B9B96);
const Color _darkAction = Color(0xFF7FC2BA);
const Color _darkInk = Color(0xFF0B1010);
const Color _lightGoldInk = Color(0xFF8A6A00);

bool challengeIsDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color challengeSurface(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context)
      ? _darkSurface
      : scheme.surface.withValues(alpha: 0.82);
}

Color challengeRaisedSurface(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context)
      ? _darkSurfaceRaised
      : scheme.surfaceContainerHighest.withValues(alpha: 0.55);
}

Color challengeBorder(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context)
      ? _darkBorder
      : scheme.outlineVariant.withValues(alpha: 0.45);
}

Color challengeText(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context) ? _darkText : scheme.onSurface;
}

Color challengeSecondaryText(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context)
      ? _darkSecondaryText
      : scheme.onSurface.withValues(alpha: 0.68);
}

Color challengeMutedText(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context)
      ? _darkMutedText
      : scheme.onSurface.withValues(alpha: 0.55);
}

/// Gold accent for decorative marks and celebration. Deep gold ink is used on
/// light surfaces so the accent stays readable.
Color challengeAccent(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context) ? scheme.secondary : _lightGoldInk;
}

/// Solid fill for primary actions. Mirrors Journey's teal-on-dark action.
Color challengeAction(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context) ? _darkAction : scheme.primary;
}

Color challengeOnAction(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return challengeIsDark(context) ? _darkInk : scheme.onPrimary;
}

/// Shared duration for Challenge progress animations. Reduced-motion users get
/// an instant jump instead of a tween.
Duration challengeProgressDuration(BuildContext context) =>
    MediaQuery.of(context).disableAnimations
    ? Duration.zero
    : const Duration(milliseconds: 400);

BoxDecoration challengeCardDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: challengeSurface(context),
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: challengeBorder(context)),
    boxShadow: [
      BoxShadow(
        color: challengeIsDark(context)
            ? Colors.black.withValues(alpha: 0.30)
            : scheme.primary.withValues(alpha: 0.04),
        blurRadius: 18,
        offset: const Offset(0, 7),
      ),
    ],
  );
}

BoxDecoration challengeRaisedDecoration(
  BuildContext context, {
  bool selected = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final isDark = challengeIsDark(context);
  if (selected) {
    return BoxDecoration(
      color: scheme.secondary.withValues(alpha: isDark ? 0.16 : 0.10),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: scheme.secondary.withValues(alpha: isDark ? 0.55 : 0.50),
        width: 1.4,
      ),
    );
  }
  return BoxDecoration(
    color: challengeRaisedSurface(context),
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: challengeBorder(context), width: 1.1),
  );
}

/// Compact header mirroring Journey's compact header: emblem, title, subtitle,
/// optional back button and optional trailing widget.
class ChallengeCompactHeader extends StatelessWidget {
  const ChallengeCompactHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.onBackPressed,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: isDark
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.72)
            : scheme.surface.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? scheme.onSurface.withValues(alpha: 0.08)
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showBackButton)
            _HeaderIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'رجوع',
              onTap: onBackPressed ?? () => appBack(context),
            )
          else
            const SizedBox(width: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Opacity(
                      opacity: 0.75,
                      child: Image.asset(
                        AppAssets.logoEmblem,
                        width: 18,
                        height: 18,
                        color: isDark ? scheme.secondary : null,
                        colorBlendMode: isDark ? BlendMode.srcIn : null,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.mosque_rounded,
                          size: 18,
                          color: challengeAccent(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: challengeText(context),
                          fontSize: 20,
                          fontFamily: 'IBMPlexSansArabic',
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: challengeSecondaryText(context),
                      fontSize: 12.5,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ] else
            const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark
            ? scheme.onSurface.withValues(alpha: 0.06)
            : scheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Icon(icon, size: 18, color: challengeAccent(context)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Section title with the gold underline Journey uses above content groups.
class ChallengeSectionHeader extends StatelessWidget {
  const ChallengeSectionHeader({super.key, required this.title, this.caption});

  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: challengeText(context),
            fontSize: 19,
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 32,
          height: 3,
          decoration: BoxDecoration(
            color: scheme.secondary,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 8),
          Text(
            caption!,
            style: TextStyle(
              color: challengeSecondaryText(context),
              fontSize: 12.5,
              fontFamily: 'IBMPlexSansArabic',
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// Calm surface card with Journey's radius, border and subtle shadow.
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: challengeCardDecoration(context),
      child: child,
    );
  }
}

/// Full-width primary action matching Journey's elevated action treatment.
class ChallengePrimaryButton extends StatelessWidget {
  const ChallengePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: challengeAction(context),
          foregroundColor: challengeOnAction(context),
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Compact progress ring mirroring Journey's summary-card ring.
class ChallengeProgressRing extends StatelessWidget {
  const ChallengeProgressRing({
    super.key,
    required this.progress,
    required this.label,
    required this.caption,
    this.size = 92,
    this.semanticsLabel = 'نسبة الإنجاز',
  });

  final double progress;
  final String label;
  final String caption;
  final double size;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The progress indicator's built-in semantics require a numeric value, so
    // Challenge provides its own node with Arabic-Indic digits. The node keeps
    // the final value while the visual fill animates toward it.
    return Semantics(
      container: true,
      label: semanticsLabel,
      value: label,
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: progress.clamp(0.0, 1.0)),
                duration: challengeProgressDuration(context),
                curve: Curves.easeOut,
                builder: (context, value, _) => SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: value,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    backgroundColor: challengeBorder(
                      context,
                    ).withValues(alpha: 0.95),
                    valueColor: AlwaysStoppedAnimation<Color>(scheme.secondary),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: challengeText(context),
                      fontSize: 20,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    caption,
                    style: TextStyle(
                      color: challengeSecondaryText(context),
                      fontSize: 11.5,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin animated progress bar used for today and overall progress.
///
/// Semantics expose the final Arabic-Indic value while the fill tweens toward
/// it, so assistive technology never reads an intermediate number.
class ChallengeProgressBar extends StatelessWidget {
  const ChallengeProgressBar({
    super.key,
    required this.progress,
    required this.semanticsLabel,
    required this.semanticsValue,
    this.height = 8,
  });

  final double progress;
  final String semanticsLabel;
  final String semanticsValue;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: semanticsLabel,
      value: semanticsValue,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: progress.clamp(0.0, 1.0)),
          duration: challengeProgressDuration(context),
          curve: Curves.easeOut,
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            minHeight: height,
            borderRadius: BorderRadius.circular(height),
            backgroundColor: challengeBorder(context),
            color: scheme.secondary,
          ),
        ),
      ),
    );
  }
}

/// Calm, read-only preview of the five daily tasks.
///
/// Deliberately has no [InkWell], checkbox, toggle decoration or tap handler so
/// it never reads as an interactive control.
class ChallengeTaskPreviewList extends StatelessWidget {
  const ChallengeTaskPreviewList({super.key, required this.titles});

  final List<String> titles;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChallengeCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < titles.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: challengeAccent(context).withValues(alpha: 0.85),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      titles[i],
                      style: TextStyle(
                        color: challengeText(context),
                        fontSize: 15,
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Interactive task row used by Daily.
///
/// The not-started Intro uses [ChallengeTaskPreviewList] instead, so this widget
/// always exposes a toggle and never renders a read-only checkbox.
class ChallengeTaskTile extends StatelessWidget {
  const ChallengeTaskTile({
    super.key,
    required this.title,
    required this.onChanged,
    this.value = false,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);
    final accent = scheme.secondary;
    final foreground = value
        ? (isDark ? accent : challengeAccent(context))
        : challengeText(context);

    final leading = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: value ? accent : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: value ? accent : challengeBorder(context),
          width: 1.5,
        ),
      ),
      child: value
          ? Icon(Icons.check_rounded, size: 16, color: scheme.onSecondary)
          : null,
    );

    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      decoration: challengeRaisedDecoration(context, selected: value),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 15,
                      fontFamily: 'IBMPlexSansArabic',
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        checked: value,
        label: title,
        value: value ? 'مكتمل' : 'غير مكتمل',
        onTap: () => onChanged(!value),
        child: ExcludeSemantics(child: tile),
      ),
    );
  }
}

/// Calm, shared presentation for loading, error and empty Challenge states.
class ChallengeStatusView extends StatelessWidget {
  const ChallengeStatusView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = challengeIsDark(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: isDark
                      ? scheme.secondary.withValues(alpha: 0.10)
                      : scheme.primary.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark
                        ? scheme.secondary.withValues(alpha: 0.18)
                        : scheme.primary.withValues(alpha: 0.08),
                  ),
                ),
                child: loading
                    ? const Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Icon(icon, color: challengeAccent(context), size: 40),
              ),
              const SizedBox(height: 26),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: challengeText(context),
                  fontSize: 24,
                  fontFamily: 'IBMPlexSansArabic',
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: challengeSecondaryText(context),
                  fontSize: 14,
                  fontFamily: 'IBMPlexSansArabic',
                  fontWeight: FontWeight.w500,
                  height: 1.8,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 28),
                ChallengePrimaryButton(
                  label: actionLabel!,
                  onPressed: onAction!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
