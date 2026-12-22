import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'package:mujahid/shared/utils/arabic_digits.dart';
import 'package:mujahid/shared/widgets/worship_background.dart';
import 'package:mujahid/shared/widgets/worship_buttons.dart';
import 'package:mujahid/shared/widgets/worship_ornament.dart';
import 'package:mujahid/shared/widgets/worship_skyline.dart';
import 'package:mujahid/shared/widgets/worship_top_bar.dart';

import '../../../intelligent_reminders/domain/use_cases/record_routine_completion.dart';
import '../state/custom_tasbih_controller.dart';
import '../state/tasbih_history_store.dart';
import '../widgets/tasbih_bead_strand.dart';
import '../widgets/tasbih_digital_counter.dart';
import '../widgets/tasbih_history_sheet.dart';
import '../widgets/tasbih_progress_ring.dart';

enum _SibhaStyle { beads, digital }

const _suggestedDhikr = <String>[
  'سبحان الله',
  'الحمد لله',
  'الله أكبر',
  'لا إله إلا الله',
  'أستغفر الله',
  'سبحان الله وبحمده',
  'لا حول ولا قوة إلا بالله',
];

/// The misbaha works only with the dhikr the user writes: they enter the
/// remembrance, choose how many times to repeat it, then count it with the
/// bead strand and the tap ring.
class GoodDeedsPage extends StatefulWidget {
  const GoodDeedsPage({super.key});

  @override
  State<GoodDeedsPage> createState() => _GoodDeedsPageState();
}

class _GoodDeedsPageState extends State<GoodDeedsPage> {
  static const _preferredStyleKey = 'good_deeds.preferred_tasbih_style';
  late final CustomTasbihController _controller;
  late final TextEditingController _dhikrInput;
  final _routineRecorder = RecordRoutineCompletion();
  bool _routineEventRecorded = false;

  bool _editing = true;
  int _selectedTarget = 33;
  _SibhaStyle _style = _SibhaStyle.beads;
  bool _styleChosenByUser = false;

  @override
  void initState() {
    super.initState();
    _controller = CustomTasbihController();
    _dhikrInput = TextEditingController();
    _loadPreferredStyle();
  }

  Future<void> _loadPreferredStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_preferredStyleKey);
    final style = saved == 'digital' ? _SibhaStyle.digital : _SibhaStyle.beads;
    if (mounted && !_styleChosenByUser) setState(() => _style = style);
  }

  Future<void> _setStyle(_SibhaStyle style) async {
    _styleChosenByUser = true;
    setState(() => _style = style);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _preferredStyleKey,
      style == _SibhaStyle.digital ? 'digital' : 'beads',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _dhikrInput.dispose();
    super.dispose();
  }

  void _goHome() => appBack(context);

  Future<void> _saveToHistory() async {
    if (!_controller.hasDhikr || _controller.count == 0) return;

    final palette = WorshipPalette.of(context);
    final count = _controller.count;
    _recordRoutineEvent();
    await TasbihHistoryStore().add(
      TasbihHistoryEntry(
        dhikr: _controller.dhikr,
        target: _controller.target,
        count: count,
        savedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;

    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: palette.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Row(
            children: [
              Icon(
                Icons.bookmark_added_rounded,
                size: 18,
                color: palette.goldSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'حُفظ ${arabicDigits(count)} تسبيحة في السجل',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.onButton,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  void _handleTap() {
    if (!_controller.hasDhikr) return;
    if (_controller.isCompleted) return;

    final result = _controller.tap();
    switch (result) {
      case CustomTasbihTapResult.counted:
        HapticFeedback.selectionClick();
      case CustomTasbihTapResult.completed:
        HapticFeedback.mediumImpact();
        _recordRoutineEvent();
      case CustomTasbihTapResult.ignored:
        break;
    }
  }

  void _recordRoutineEvent() {
    if (_routineEventRecorded || !_controller.hasDhikr) return;
    final sessionId = _controller.sessionId;
    if (sessionId.isEmpty) return;
    _routineEventRecorded = true;
    _routineRecorder.tasbihSession(
      sessionId: sessionId,
      occurredAt: DateTime.now(),
      count: _controller.count,
    );
  }

  void _start() {
    final text = _dhikrInput.text.trim();
    if (text.isEmpty) return;

    FocusScope.of(context).unfocus();
    _controller.start(text, target: _selectedTarget);
    _routineEventRecorded = false;
    setState(() => _editing = false);
    HapticFeedback.lightImpact();
  }

  void _edit() {
    _dhikrInput.text = _controller.dhikr;
    _dhikrInput.selection = TextSelection.collapsed(
      offset: _dhikrInput.text.length,
    );
    _selectedTarget = _controller.target;
    setState(() => _editing = true);
  }

  void _cancelEdit() {
    if (!_controller.hasDhikr) return;
    setState(() => _editing = false);
  }

  Future<void> _confirmReset() async {
    final palette = WorshipPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border),
        ),
        title: Text(
          'ابدأ من جديد؟',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: palette.heading,
          ),
        ),
        content: Text(
          'سيتم تصفير عدّاد ذكرك الحالي مع الاحتفاظ بنص الذكر. '
          'يمكنك بعدها البدء من جديد.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            height: 1.8,
            color: palette.muted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'إلغاء',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w600,
                color: palette.muted,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: palette.button,
              foregroundColor: palette.onButton,
              textStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _controller.resetCount();
    HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final compactHeight = MediaQuery.sizeOf(context).height < 900;
    return Scaffold(
      body: WorshipBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 380;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          WorshipTopBar(
                            title: 'السبحة',
                            onBack: _goHome,
                            trailing: compact
                                ? _HistoryButton(
                                    onPressed: () =>
                                        showTasbihHistorySheet(context),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _SibhaStyleToggle(
                                        style: _style,
                                        onChanged: _setStyle,
                                      ),
                                      const SizedBox(width: 6),
                                      _HistoryButton(
                                        onPressed: () =>
                                            showTasbihHistorySheet(context),
                                      ),
                                    ],
                                  ),
                          ),
                          if (compact)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: 12,
                                bottom: 6,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: _SibhaStyleToggle(
                                  style: _style,
                                  onChanged: _setStyle,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  Expanded(child: _buildBody(context)),
                  if (_showCounterActions) _buildCounterActions(context),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: WorshipSkyline(height: compactHeight ? 48 : 88),
                  ),
                  SizedBox(height: compactHeight ? 2 : 6),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: WorshipOrnament(),
                  ),
                  SizedBox(height: compactHeight ? 4 : 14),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_editing || !_controller.hasDhikr) {
      return _buildInput(context);
    }
    if (_controller.isCompleted) {
      return _buildCompletion(context);
    }
    return _buildCounter(context);
  }

  bool get _showCounterActions =>
      !_editing && _controller.hasDhikr && !_controller.isCompleted;

  Widget _buildCounterActions(BuildContext context) {
    final canSave = _controller.count > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
      child: Row(
        children: [
          Expanded(
            child: _CounterAction(
              icon: Icons.refresh_rounded,
              label: 'تصفير',
              onPressed: _confirmReset,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _CounterAction(
              icon: Icons.bookmark_add_outlined,
              label: 'حفظ',
              highlighted: true,
              onPressed: canSave ? _saveToHistory : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _CounterAction(
              icon: Icons.edit_outlined,
              label: 'تغيير الذكر',
              onPressed: _edit,
            ),
          ),
        ],
      ),
    );
  }

  String _targetLabel(int target) =>
      target <= 0 ? 'بلا حدود' : '${arabicDigits(target)} مرة';

  Widget _suggestionPicker(WorshipPalette palette, {required bool compact}) {
    final chips = [
      for (final suggestion in _suggestedDhikr)
        ActionChip(
          label: Text(
            suggestion,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: palette.heading,
            ),
          ),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          onPressed: () {
            _dhikrInput.value = TextEditingValue(
              text: suggestion,
              selection: TextSelection.collapsed(offset: suggestion.length),
            );
            setState(() {});
          },
        ),
    ];
    if (compact) {
      return SizedBox(
        height: 38,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: chips),
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.start,
      spacing: 8,
      runSpacing: 4,
      children: chips,
    );
  }

  Widget _buildInput(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final canStart = _dhikrInput.text.trim().isNotEmpty;
    final compact =
        MediaQuery.sizeOf(context).height < 680 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
      child: Column(
        children: [
          const SizedBox(height: 2),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(
              minHeight: compact ? 0 : MediaQuery.sizeOf(context).height * .62,
            ),
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 18,
              compact ? 14 : 18,
              compact ? 16 : 18,
              compact ? 14 : 16,
            ),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.iconBackground,
                        border: Border.all(
                          color: palette.goldSoft.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Icon(
                        Icons.edit_note_rounded,
                        size: 21,
                        color: palette.gold,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'سبّح بذكرك',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: palette.heading,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'اكتب الذكر الذي تريده، واختر العدد، ثم ابدأ.',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              height: 1.6,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 8 : 18),
                TextField(
                  controller: _dhikrInput,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  minLines: 1,
                  maxLines: compact ? 2 : 3,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 18,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                    color: palette.heading,
                  ),
                  decoration: InputDecoration(
                    hintText: 'مثال: سُبْحَانَ اللهِ وَبِحَمْدِهِ',
                    hintStyle: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      color: palette.muted.withValues(alpha: 0.75),
                    ),
                    filled: true,
                    fillColor: palette.backgroundTop,
                    contentPadding: EdgeInsets.all(compact ? 10 : 14),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.gold, width: 1.4),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 4 : 10),
                _suggestionPicker(palette, compact: compact),
                SizedBox(height: compact ? 8 : 18),
                Text(
                  'العدد المطلوب',
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (
                      var i = 0;
                      i < CustomTasbihController.targets.length;
                      i++
                    ) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _TargetChip(
                          value: CustomTasbihController.targets[i],
                          selected:
                              _selectedTarget ==
                              CustomTasbihController.targets[i],
                          onTap: (value) =>
                              setState(() => _selectedTarget = value),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: compact ? 10 : 20),
                WorshipPrimaryButton(
                  label: 'ابدأ التسبيح',
                  icon: Icons.play_arrow_rounded,
                  onPressed: canStart ? _start : null,
                ),
                if (_controller.hasDhikr) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _cancelEdit,
                    child: Text(
                      'إلغاء التعديل والعودة لذكرك',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: palette.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCounter(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final compact = MediaQuery.sizeOf(context).height < 720;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 2, 16, compact ? 4 : 10),
      child: Column(
        children: [
          const SizedBox(height: 4),
          Text(
            'ذكرك',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _controller.dhikr,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: _dhikrFontSize(
                _controller.dhikr,
                compact: _style == _SibhaStyle.digital,
              ),
              height: 1.8,
              fontWeight: FontWeight.w700,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _targetLabel(_controller.target),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: palette.gold,
            ),
          ),
          SizedBox(height: compact ? 5 : 12),
          if (_style == _SibhaStyle.beads) ...[
            TasbihBeadStrand(
              count: _controller.count,
              target: _controller.target,
            ),
            SizedBox(height: compact ? 10 : 60),
            TasbihProgressRing(
              count: _controller.count,
              target: _controller.target,
              size: compact ? 154 : 190,
              completed: _controller.isCompleted,
              onTap: _handleTap,
            ),
          ] else
            TasbihDigitalCounter(
              count: _controller.count,
              enabled: !_controller.isCompleted,
              onTap: _handleTap,
            ),
          SizedBox(height: compact ? 2 : 8),
          Text(
            _controller.isUnlimited
                ? 'المجموع ${arabicDigits(_controller.count)} تسبيحة'
                : 'المجموع ${arabicDigits(_controller.count)} من '
                      '${arabicDigits(_controller.target)}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.gold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletion(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.94 + 0.06 * value, child: child),
        ),
        child: Column(
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.goldSoft.withValues(alpha: 0.5),
                    palette.goldSoft.withValues(alpha: 0),
                  ],
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: palette.gold,
                size: 40,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'تمّ ذكرك',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 26,
                height: 1.5,
                fontWeight: FontWeight.w800,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _controller.dhikr,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: _dhikrFontSize(_controller.dhikr, compact: true),
                height: 1.8,
                fontWeight: FontWeight.w700,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${arabicDigits(_controller.count)} من '
              '${arabicDigits(_controller.target)}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 40,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: palette.gold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'أتممت هذا العدد من ذكرك، تقبّل الله منك.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                height: 1.7,
                color: palette.muted,
              ),
            ),
            const SizedBox(height: 22),
            WorshipPrimaryButton(
              label: 'ابدأ من جديد',
              icon: Icons.refresh_rounded,
              onPressed: _controller.resetCount,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: WorshipOutlineButton(
                label: 'حفظ في السجل',
                icon: Icons.bookmark_add_outlined,
                onPressed: _saveToHistory,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: WorshipOutlineButton(
                label: 'تغيير الذكر',
                icon: Icons.edit_outlined,
                onPressed: _edit,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _dhikrFontSize(String text, {bool compact = false}) {
    final length = text.trim().length;
    final base = switch (length) {
      > 90 => 20.0,
      > 55 => 24.0,
      > 30 => 30.0,
      _ => 38.0,
    };
    return compact ? (base * 0.8).clamp(18.0, 30.0) : base;
  }
}

class _HistoryButton extends StatelessWidget {
  const _HistoryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'سجل التسبيحات',
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: palette.card,
          foregroundColor: palette.heading,
          side: BorderSide(color: palette.border),
          shape: const CircleBorder(),
        ),
        icon: const Icon(Icons.history_rounded, size: 19),
      ),
    );
  }
}

class _CounterAction extends StatelessWidget {
  const _CounterAction({
    required this.icon,
    required this.label,
    this.onPressed,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final enabled = onPressed != null;
    final active = highlighted && enabled;
    final foreground = active
        ? palette.onButton
        : enabled
        ? palette.heading
        : palette.muted.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          decoration: BoxDecoration(
            color: active ? palette.button : palette.card,
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: active ? palette.button : palette.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SibhaStyleToggle extends StatelessWidget {
  const _SibhaStyleToggle({required this.style, required this.onChanged});

  final _SibhaStyle style;
  final ValueChanged<_SibhaStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StyleTab(
            icon: Icons.blur_circular_rounded,
            label: 'خرز',
            tooltip: 'سبحة الخرز',
            active: style == _SibhaStyle.beads,
            onTap: () => onChanged(_SibhaStyle.beads),
          ),
          const SizedBox(width: 2),
          _StyleTab(
            icon: Icons.dialpad_rounded,
            label: 'رقمية',
            tooltip: 'السبحة الرقمية',
            active: style == _SibhaStyle.digital,
            onTap: () => onChanged(_SibhaStyle.digital),
          ),
        ],
      ),
    );
  }
}

class _StyleTab extends StatelessWidget {
  const _StyleTab({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: active,
        label: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 60,
            height: 32,
            decoration: BoxDecoration(
              color: active ? palette.button : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active ? palette.onButton : palette.muted,
                ),
                const SizedBox(width: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    color: active ? palette.onButton : palette.muted,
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

class _TargetChip extends StatelessWidget {
  const _TargetChip({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final label = value <= 0 ? 'بلا حدود' : '${arabicDigits(value)} مرة';
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () => onTap(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.button : palette.backgroundTop,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? palette.button : palette.border,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? palette.onButton : palette.heading,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
