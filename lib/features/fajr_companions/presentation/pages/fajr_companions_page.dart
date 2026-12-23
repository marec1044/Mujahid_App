import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../app/theme/app_colors.dart';
import '../../data/local/fajr_local_platform.dart';
import '../../data/local/fajr_local_store.dart';

class FajrCompanionsPage extends StatefulWidget {
  const FajrCompanionsPage({
    super.key,
    this.openSessionId,
    this.openSessionExpiresAt,
  });

  final String? openSessionId;
  final int? openSessionExpiresAt;

  @override
  State<FajrCompanionsPage> createState() => _FajrCompanionsPageState();
}

class _FajrCompanionsPageState extends State<FajrCompanionsPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Color get _ink => Theme.of(context).colorScheme.onSurface;
  static final _green = AppColors.primary;
  Color get _paper => Theme.of(context).scaffoldBackgroundColor;
  static final _prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
  static final _days = <int, String>{
    DateTime.saturday: 'السبت',
    DateTime.sunday: 'الأحد',
    DateTime.monday: 'الإثنين',
    DateTime.tuesday: 'الثلاثاء',
    DateTime.wednesday: 'الأربعاء',
    DateTime.thursday: 'الخميس',
    DateTime.friday: 'الجمعة',
  };

  final _store = FajrLocalStore();
  final _platform = FajrLocalPlatform();
  List<FajrLocalList> _lists = [];
  List<FajrLocalHistoryItem> _history = [];
  bool _loading = true;
  bool _refreshingHistory = false;
  bool _historySheetOpen = false;
  bool _appResumed = true;
  Timer? _historyRefreshTimer;
  StateSetter? _setHistorySheetState;
  late final AnimationController _phraseAnimation;

  @override
  void initState() {
    super.initState();
    _phraseAnimation = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (_appResumed) {
      _load();
      _startHistoryRefresh();
    } else {
      _stopHistoryRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _historyRefreshTimer?.cancel();
    _phraseAnimation.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final lists = await _store.loadLists();
    final history = await _store.loadHistory();
    if (!mounted) return;
    setState(() {
      _lists = lists;
      _history = history;
      _loading = false;
    });
    _setHistorySheetState?.call(() {});
  }

  Future<void> _refreshHistory() async {
    if (_refreshingHistory) return;
    _refreshingHistory = true;
    try {
      final updated = await _store.loadHistory();
      if (!mounted || _sameHistory(_history, updated)) return;
      setState(() => _history = updated);
      _setHistorySheetState?.call(() {});
    } finally {
      _refreshingHistory = false;
    }
  }

  bool _sameHistory(
    List<FajrLocalHistoryItem> left,
    List<FajrLocalHistoryItem> right,
  ) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      final a = left[index];
      final b = right[index];
      if (a.startedAt != b.startedAt ||
          a.status != b.status ||
          a.phone != b.phone ||
          a.contactName != b.contactName ||
          a.listName != b.listName) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _paper,
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      leading: Navigator.of(context).canPop()
          ? const Directionality(
              textDirection: TextDirection.rtl,
              child: BackButton(),
            )
          : null,
      titleSpacing: 4,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'صحبة الصلاة',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          Text(
            'كن عونًا لأصحابك على الصلاة',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      actions: [
        IconButton.filledTonal(
          tooltip: 'سجل التذكيرات',
          onPressed: _showHistory,
          icon: Icon(Icons.history_rounded),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.iconBackground,
            foregroundColor: _green,
          ),
        ),
        SizedBox(width: 6),
      ],
    ),
    body: SafeArea(
      child: _loading ? Center(child: CircularProgressIndicator()) : _home(),
    ),
  );

  Widget _home() => RefreshIndicator(
    onRefresh: _load,
    child: CustomScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: _heroCard(),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _summaryStrip(),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مواعيد الصحبة',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      Text(
                        _lists.isEmpty
                            ? 'اختر أصحابك وكن سببًا في تذكيرهم بالصلاة'
                            : 'رتّب لهم تذكيرًا يعينهم على الصلاة',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_lists.isEmpty)
          SliverToBoxAdapter(child: _emptyLists())
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 40),
            sliver: SliverList.builder(
              itemCount: _lists.length,
              itemBuilder: (context, index) => _listCard(_lists[index]),
            ),
          ),
      ],
    ),
  );

  Widget _heroCard() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.primary, AppColors.cardTeal],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: .17),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _IslamicPatternPainter(
                color: Colors.white.withValues(alpha: .055),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(19, 18, 19, 17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .13),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          size: 14,
                          color: AppColors.gold,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'رفقة على الطاعة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16),
              AnimatedBuilder(
                animation: _phraseAnimation,
                builder: (context, child) => Opacity(
                  opacity: .84 + _phraseAnimation.value * .16,
                  child: Transform.scale(
                    scale: .985 + _phraseAnimation.value * .015,
                    alignment: Alignment.centerRight,
                    child: child,
                  ),
                ),
                child: Text(
                  'كن عونًا\nلأصحابك على الصلاة',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(height: 8),
              Text(
                'اختر أصحابك وحدّد صلاة أو الصلوات الخمس. سيتصل بهم التطبيق تلقائيًا في وقتها؛ فكن عونًا لهم واحتسب الأجر.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .9),
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
              SizedBox(height: 17),
              FilledButton.icon(
                onPressed: _editList,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.darkText,
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: Icon(Icons.notifications_active_rounded, size: 18),
                label: Text(
                  _lists.isEmpty ? 'أنشئ مجموعتك' : 'أنشئ مجموعة جديدة',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _summaryStrip() {
    final contacts = _lists.fold<int>(
      0,
      (sum, list) => sum + list.contacts.length,
    );
    final active = _lists.where((list) => list.enabled).length;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withValues(alpha: .7)),
      ),
      child: Row(
        children: [
          _summaryItem('${_lists.length}', 'قوائم', Icons.list_alt_rounded),
          _summaryDivider(),
          _summaryItem('$contacts', 'أصحاب', Icons.people_alt_outlined),
          _summaryDivider(),
          _summaryItem('$active', 'مواعيد فعّالة', Icons.alarm_on_rounded),
        ],
      ),
    );
  }

  Widget _summaryItem(String value, String label, IconData icon) => Expanded(
    child: Column(
      children: [
        Icon(icon, color: _green, size: 18),
        SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        SizedBox(height: 1),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget _summaryDivider() =>
      Container(height: 37, width: 1, color: AppColors.border);

  Widget _emptyLists() => Padding(
    padding: EdgeInsets.fromLTRB(20, 12, 20, 80),
    child: Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 19),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.border.withValues(alpha: .8)),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.diversity_1_rounded, color: _green, size: 28),
          ),
          SizedBox(height: 14),
          Text(
            'من أول صاحب تريد تذكيره بالصلاة؟',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'اختر أصحابك، وحدد الصلاة والوقت المناسب لتشجيعهم على أدائها.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.6,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _listCard(FajrLocalList list) {
    final initialNames = list.contacts
        .take(3)
        .map((contact) => contact.name)
        .toList();
    final moreCount = list.contacts.length - initialNames.length;
    return Container(
      margin: EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: list.enabled
              ? AppColors.primary.withValues(alpha: .28)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: .035),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 13, 14, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.iconBackground,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    list.enabled
                        ? Icons.call_rounded
                        : Icons.phone_disabled_rounded,
                    color: _green,
                    size: 21,
                  ),
                ),
                SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        list.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        list.enabled
                            ? 'تذكير ${list.allPrayers ? 'الصلوات الخمس' : list.prayerName} مفعّل'
                            : 'التذكير متوقف حاليًا',
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: list.enabled,
                  activeTrackColor: _green,
                  inactiveTrackColor: Color(0xFFD1D5D4),
                  activeThumbColor: Colors.white,
                  inactiveThumbColor: Colors.white,
                  onChanged: (value) => _toggle(list, value),
                ),
              ],
            ),
            SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.softSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, color: _green, size: 19),
                  SizedBox(width: 9),
                  Text(
                    _formatTime(list.hour, list.minute),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  SizedBox(width: 9),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.iconBackground,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      list.allPrayers ? 'الصلوات الخمس' : list.prayerName,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Spacer(),
                  Text(
                    '${list.contacts.length} أصدقاء',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 66,
                  child: Stack(
                    children: [
                      for (var i = 0; i < initialNames.length; i++)
                        PositionedDirectional(
                          start: i * 19,
                          child: CircleAvatar(
                            radius: 15,
                            backgroundColor: i.isEven
                                ? AppColors.iconBackground
                                : Color(0xFFDCE9E4),
                            child: Text(
                              initialNames[i].isEmpty
                                  ? '؟'
                                  : initialNames[i][0],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _green,
                              ),
                            ),
                          ),
                        ),
                      SizedBox(width: 66, height: 31),
                    ],
                  ),
                ),
                Expanded(
                  child: Text(
                    '${initialNames.join('، ')}${moreCount > 0 ? ' و$moreCount آخرين' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: _ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 11),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    list.enabled
                        ? 'ساعد أصحابك على المحافظة على الصلاة.'
                        : 'فعّل التذكير لتبدأ أثرًا طيبًا.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _editList(list),
                  style: TextButton.styleFrom(
                    foregroundColor: _green,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: Icon(Icons.tune_rounded, size: 17),
                  label: Text('تعديل'),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'حذف القائمة',
                  onPressed: () => _deleteList(list),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFB76F61),
                    size: 20,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String title, String subtitle, {Widget? action}) => Padding(
    padding: EdgeInsets.fromLTRB(18, 15, 18, 12),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.iconBackground,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(Icons.history_rounded, color: _green),
        ),
        SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        ?action,
      ],
    ),
  );

  Future<void> _showHistory() async {
    await _refreshHistory();
    if (!mounted) return;
    _historySheetOpen = true;
    _startHistoryRefresh();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (_) => StatefulBuilder(
          builder: (context, setSheetState) {
            _setHistorySheetState = setSheetState;
            return FractionallySizedBox(
              heightFactor: .9,
              child: _historyPage(),
            );
          },
        ),
      );
    } finally {
      _historySheetOpen = false;
      _stopHistoryRefresh();
      _setHistorySheetState = null;
      await _refreshHistory();
    }
  }

  void _startHistoryRefresh() {
    if (!_historySheetOpen || !_appResumed || _historyRefreshTimer != null) {
      return;
    }
    _historyRefreshTimer = Timer.periodic(
      Duration(seconds: 5),
      (_) => _refreshHistory(),
    );
  }

  void _stopHistoryRefresh() {
    _historyRefreshTimer?.cancel();
    _historyRefreshTimer = null;
  }

  Widget _historyPage() => Column(
    children: [
      _header(
        'سجل التذكيرات',
        'تابع التذكيرات التي بدأت لأصحابك',
        action: _history.isEmpty
            ? null
            : IconButton.filledTonal(
                tooltip: 'مسح السجل',
                onPressed: _confirmClearHistory,
                style: IconButton.styleFrom(
                  backgroundColor: Color(0xFFF8EEEE),
                  foregroundColor: Color(0xFFB76F61),
                ),
                icon: Icon(Icons.delete_outline_rounded),
              ),
      ),
      Expanded(
        child: _history.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.iconBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.history_rounded,
                        color: AppColors.primary,
                        size: 27,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'لا توجد تذكيرات سابقة',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'ستظهر هنا الاتصالات التي تمت لأصحابك.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 22),
                children: [
                  _historySummary(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 20, 4, 10),
                    child: Text(
                      'آخر تذكيرات الصلاة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  for (final item in _history) _historyCard(item),
                ],
              ),
      ),
    ],
  );

  Future<void> _confirmClearHistory() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('مسح سجل التذكيرات؟'),
        content: Text('هل تريد مسح سجل التذكيرات؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('مسح السجل'),
          ),
        ],
      ),
    );
    if (clear != true) return;
    await _store.clearHistory();
    if (mounted) {
      setState(() => _history = []);
      _setHistorySheetState?.call(() {});
    }
  }

  Widget _historySummary() {
    final started = _history.where((item) => item.status == 'started').length;
    final failed = _history.where((item) => item.status == 'failed').length;
    final permission = _history.length - started - failed;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.cardTeal],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          _historyMetric('${_history.length}', 'محاولة', Icons.call_rounded),
          _historyMetric('$started', 'بدأت', Icons.check_circle_outline),
          _historyMetric('$failed', 'تعذرت', Icons.error_outline_rounded),
          if (permission > 0)
            _historyMetric('$permission', 'تحتاج إذنًا', Icons.lock_outline),
        ],
      ),
    );
  }

  Widget _historyMetric(String value, String label, IconData icon) => Expanded(
    child: Column(
      children: [
        Icon(icon, size: 17, color: AppColors.gold),
        SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _historyCard(FajrLocalHistoryItem item) {
    final started = item.status == 'started';
    final failed = item.status == 'failed';
    final color = started
        ? AppColors.primary
        : failed
        ? Color(0xFFB76F61)
        : AppColors.darkText;
    final state = started
        ? 'بدأ الاتصال'
        : failed
        ? 'تعذرت المحاولة'
        : 'الإذن مطلوب';
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: .75)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: started
                ? AppColors.iconBackground
                : failed
                ? Color(0xFFF8EEEE)
                : AppColors.sand.withValues(alpha: .45),
            child: Icon(
              started
                  ? Icons.call_made_rounded
                  : failed
                  ? Icons.call_missed_outgoing_rounded
                  : Icons.lock_outline_rounded,
              color: color,
              size: 19,
            ),
          ),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.contactName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _ink,
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  item.phone,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '${item.listName} • ${_formatDate(item.startedAt)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 6),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: started
                  ? AppColors.iconBackground
                  : failed
                  ? Color(0xFFF8EEEE)
                  : AppColors.sand.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              state,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editList([FajrLocalList? existing]) async {
    final result = await showModalBottomSheet<FajrLocalList>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: _LocalListEditor(
          initial: existing,
          days: _days,
          platform: _platform,
          onCalculatePrayerTime: _calculatePrayerTime,
          onCalculatePrayerTimes: _calculatePrayerTimes,
        ),
      ),
    );
    if (result != null) await _saveList(result);
  }

  Future<void> _saveList(FajrLocalList list) async {
    try {
      if (list.enabled) {
        if (list.contacts.isEmpty) {
          throw Exception('أضف رقمًا واحدًا على الأقل للقائمة.');
        }
        if (!await _platform.requestCallPermissions()) {
          throw Exception(
            'اسمح بإجراء المكالمات حتى يتصل التطبيق بأصحابك في الموعد.',
          );
        }
        if (!await _platform.canScheduleExactAlarms()) {
          await _platform.requestExactAlarmAccess();
          if (!await _platform.canScheduleExactAlarms()) {
            throw Exception(
              'فعّل السماح بالتذكيرات المجدولة ثم احفظ التذكير مرة أخرى.',
            );
          }
        }
        await _platform.schedule(list, await _upcoming(list));
      } else {
        await _platform.cancel(list.id);
      }
      final updated = [..._lists.where((item) => item.id != list.id), list];
      await _store.saveLists(updated);
      if (!mounted) return;
      setState(() => _lists = updated);
      _toast(
        list.enabled ? 'تم تفعيل تذكير الصلاة لأصحابك.' : 'تم إيقاف التذكير.',
      );
    } catch (error) {
      try {
        await _platform.cancel(list.id);
      } catch (_) {}
      final inactive = list.copyWith(enabled: false);
      final updated = [..._lists.where((item) => item.id != list.id), inactive];
      await _store.saveLists(updated);
      if (mounted) setState(() => _lists = updated);
      if (mounted) _toast(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _toggle(FajrLocalList list, bool enabled) =>
      _saveList(list.copyWith(enabled: enabled));

  Future<void> _deleteList(FajrLocalList list) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف القائمة؟'),
        content: Text('سيتم حذف تذكير «${list.name}» وإلغاء مواعيده.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('حذف'),
          ),
        ],
      ),
    );
    if (remove != true) return;
    await _platform.cancel(list.id);
    final updated = _lists.where((item) => item.id != list.id).toList();
    await _store.saveLists(updated);
    if (mounted) setState(() => _lists = updated);
  }

  Future<List<Map<String, Object?>>> _upcoming(FajrLocalList list) async {
    final now = DateTime.now();
    if (!list.allPrayers) {
      for (var offset = 0; offset < 8; offset++) {
        final day = DateTime(now.year, now.month, now.day + offset);
        if (!list.weekDays.contains(day.weekday)) continue;
        final at = DateTime(
          day.year,
          day.month,
          day.day,
          list.hour,
          list.minute,
        );
        if (at.isAfter(now.add(Duration(seconds: 5)))) {
          return [
            {
              'prayerName': list.prayerName,
              'hour': list.hour,
              'minute': list.minute,
              'triggers': [at.millisecondsSinceEpoch],
            },
          ];
        }
      }
      throw Exception('لا يوجد موعد قادم في الأيام المحددة.');
    }

    final coordinates = await _getCoordinates();
    final triggersByPrayer = {
      for (final prayer in _prayerNames) prayer: <int>[],
    };
    for (var offset = 0; offset <= 1825; offset++) {
      if (offset > 0 && offset % 60 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      final day = DateTime(now.year, now.month, now.day + offset);
      if (!list.weekDays.contains(day.weekday)) continue;
      final times = _prayerTimesForDay(day, coordinates);
      for (final prayer in _prayerNames) {
        final at = times[prayer]!;
        if (at.isAfter(now.add(Duration(seconds: 5)))) {
          triggersByPrayer[prayer]!.add(at.millisecondsSinceEpoch);
        }
      }
    }
    return [
      for (final prayer in _prayerNames)
        if (triggersByPrayer[prayer]!.isNotEmpty)
          {'prayerName': prayer, 'triggers': triggersByPrayer[prayer]},
    ];
  }

  Future<TimeOfDay> _calculatePrayerTime(String prayerName) async {
    final times = await _calculatePrayerTimes();
    return times[prayerName] ?? times['الفجر']!;
  }

  Future<Map<String, TimeOfDay>> _calculatePrayerTimes() async {
    final coordinates = await _getCoordinates();
    final times = _prayerTimesForDay(DateTime.now(), coordinates);
    return {
      for (final entry in times.entries)
        entry.key: TimeOfDay.fromDateTime(entry.value),
    };
  }

  Future<Coordinates> _getCoordinates() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception('اسمح بالوصول إلى الموقع لحساب وقت الصلاة.');
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('فعّل خدمة الموقع لحساب وقت الصلاة.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return Coordinates(position.latitude, position.longitude);
  }

  Map<String, DateTime> _prayerTimesForDay(
    DateTime day,
    Coordinates coordinates,
  ) {
    final times = PrayerTimes(
      coordinates,
      DateComponents(day.year, day.month, day.day),
      CalculationMethod.egyptian.getParameters(),
    );
    return {
      'الفجر': times.fajr,
      'الظهر': times.dhuhr,
      'العصر': times.asr,
      'المغرب': times.maghrib,
      'العشاء': times.isha,
    };
  }

  String _formatTime(int hour, int minute) =>
      TimeOfDay(hour: hour, minute: minute).format(context);

  String _formatDate(DateTime date) =>
      '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(_featureSnackBar(message));
  }
}

class _LocalListEditor extends StatefulWidget {
  const _LocalListEditor({
    required this.initial,
    required this.days,
    required this.platform,
    required this.onCalculatePrayerTime,
    required this.onCalculatePrayerTimes,
  });

  final FajrLocalList? initial;
  final Map<int, String> days;
  final FajrLocalPlatform platform;
  final Future<TimeOfDay> Function(String prayerName) onCalculatePrayerTime;
  final Future<Map<String, TimeOfDay>> Function() onCalculatePrayerTimes;

  @override
  State<_LocalListEditor> createState() => _LocalListEditorState();
}

class _LocalListEditorState extends State<_LocalListEditor> {
  static final _prayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String _prayer = widget.initial?.prayerName ?? 'الفجر';
  late bool _allPrayers = widget.initial?.allPrayers ?? false;
  late TimeOfDay _time = TimeOfDay(
    hour: widget.initial?.hour ?? 5,
    minute: widget.initial?.minute ?? 0,
  );
  late final Set<int> _days = {...?widget.initial?.weekDays}
    ..addAll(widget.initial?.weekDays ?? widget.days.keys);
  late final List<FajrLocalContact> _contacts = [...?widget.initial?.contacts];
  late int _interval = widget.initial?.intervalMinutes ?? 5;
  late bool _enabled = widget.initial?.enabled ?? true;
  Map<String, TimeOfDay>? _allPrayerTimes;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      2,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إعداد تذكير الصلاة',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'اختر الصلاة وأصحابك ووقت الاتصال.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded),
              ),
            ],
          ),
          SizedBox(height: 15),
          TextField(
            controller: _name,
            textDirection: TextDirection.rtl,
            decoration: InputDecoration(
              labelText: 'اسم القائمة',
              labelStyle: TextStyle(color: AppColors.primary),
              floatingLabelStyle: TextStyle(color: AppColors.primary),
              prefixIcon: Icon(Icons.edit_note, color: AppColors.primary),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 17,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          SizedBox(height: 12),
          _editorPanel(
            title: 'موعد التذكير',
            icon: Icons.access_time_rounded,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _allPrayers,
                activeTrackColor: Theme.of(context).colorScheme.primary,
                inactiveTrackColor: Color(0xFFD1D5D4),
                activeThumbColor: Colors.white,
                inactiveThumbColor: Colors.white,
                onChanged: (value) => setState(() => _allPrayers = value),
                title: Text(
                  'الاتصال عند كل الصلوات',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'الفجر والظهر والعصر والمغرب والعشاء',
                  style: TextStyle(fontSize: 11),
                ),
              ),
              SizedBox(height: 8),
              if (_allPrayers)
                _allPrayersCard()
              else ...[
                _sectionTitle('الصلاة'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final prayer in _prayers)
                      ChoiceChip(
                        label: Text(prayer),
                        selected: _prayer == prayer,
                        onSelected: (_) => setState(() => _prayer = prayer),
                        selectedColor: Theme.of(context).colorScheme.primary,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        side: BorderSide(
                          color: _prayer == prayer
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: _prayer == prayer
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        showCheckmark: false,
                      ),
                  ],
                ),
                SizedBox(height: 12),
                _sectionTitle('وقت الاتصال'),
                _singlePrayerTimeCard(),
              ],
              SizedBox(height: 12),
              _sectionTitle('أيام التذكير'),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final entry in widget.days.entries)
                    FilterChip(
                      label: Text(entry.value),
                      selected: _days.contains(entry.key),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      selectedColor: Theme.of(context).colorScheme.primary,
                      side: BorderSide(
                        color: _days.contains(entry.key)
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      labelStyle: TextStyle(
                        color: _days.contains(entry.key)
                            ? Colors.white
                            : Theme.of(context).colorScheme.primary,
                        fontWeight: _days.contains(entry.key)
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 11,
                      ),
                      onSelected: (selected) => setState(
                        () => selected
                            ? _days.add(entry.key)
                            : _days.remove(entry.key),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(top: 3),
                child: Text(
                  'حدّد الأيام التي تريد تذكير أصحابك فيها.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          _editorPanel(
            title: 'الأصحاب • ${_contacts.length}/8',
            icon: Icons.people_alt_outlined,
            children: [
              Text(
                'اختر من تريد إعانتهم على الصلاة.',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              for (var index = 0; index < _contacts.length; index++)
                _contactTile(index),
              SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _contacts.length >= 8 ? null : _addContact,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.primary,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(color: AppColors.border, width: .8),
                  padding: EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: Text(
                  'اختر أصحابك من جهات الاتصال',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ),
            ],
          ),
          _editorPanel(
            title: 'تنظيم الاتصالات',
            icon: Icons.tune_rounded,
            children: [
              _sectionTitle('مرات الاتصال بكل صاحب'),
              for (var index = 0; index < _contacts.length; index++)
                _callCountTile(index),
              Container(
                margin: EdgeInsets.only(top: 9),
                padding: EdgeInsets.fromLTRB(12, 5, 12, 1),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'الفاصل بين الاتصالات',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Theme.of(context).colorScheme.primary,
                      inactiveTrackColor: Color(0xFFD5E1DF),
                      thumbColor: Theme.of(context).colorScheme.primary,
                      overlayColor: AppColors.primary.withValues(alpha: .12),
                    ),
                    child: Slider(
                      value: _interval.toDouble(),
                      min: 1,
                      max: 20,
                      divisions: 19,
                      label: '$_interval د',
                      onChanged: (value) =>
                          setState(() => _interval = value.round()),
                    ),
                  ),
                  trailing: Text(
                    '$_interval د',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 5),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _enabled,
                activeTrackColor: Theme.of(context).colorScheme.primary,
                inactiveTrackColor: Color(0xFFD1D5D4),
                activeThumbColor: Colors.white,
                inactiveThumbColor: Colors.white,
                onChanged: (value) => setState(() => _enabled = value),
                title: Text(
                  'تفعيل الاتصال التلقائي',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.primary.withValues(alpha: .5),
              minimumSize: Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            icon: _busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.save_outlined),
            label: Text('حفظ التذكير'),
          ),
          SizedBox(height: 7),
          Text(
            'يمكن تعديل الصلاة والوقت والأصحاب في أي وقت.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _allPrayersCard() => Container(
    padding: EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: AppColors.border.withValues(alpha: .8)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.iconBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.mosque_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 20,
              ),
            ),
            SizedBox(width: 9),
            Expanded(
              child: Text(
                'سيتم الاتصال عند مواقيت الصلوات الخمس',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          'تُحسب المواقيت حسب موقعك، مع الالتزام بالأيام المحددة.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _previewPrayerTimes,
            icon: Icon(Icons.schedule_rounded, size: 18),
            label: Text('حساب مواقيت الصلاة'),
            style: TextButton.styleFrom(foregroundColor: AppColors.primary),
          ),
        ),
        if (_allPrayerTimes != null)
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final prayer in _prayers)
                Chip(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(color: AppColors.border),
                  label: Text(
                    '$prayer ${_allPrayerTimes![prayer]!.format(context)}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
  );

  Widget _singlePrayerTimeCard() => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: AppColors.border),
    ),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.iconBackground,
        child: Icon(Icons.alarm_rounded, color: AppColors.primary),
      ),
      title: Text(
        _time.format(context),
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      subtitle: Text('موعد صلاة $_prayer'),
      onTap: _pickTime,
      trailing: TextButton(
        onPressed: _setPrayerTime,
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
        child: Text('حساب الوقت'),
      ),
    ),
  );

  Widget _editorPanel({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) => Container(
    margin: EdgeInsets.only(bottom: 12),
    padding: EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: AppColors.border.withValues(alpha: .7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.iconBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 19,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 11),
        ...children,
      ],
    ),
  );

  Widget _sectionTitle(String title) => Padding(
    padding: EdgeInsets.only(bottom: 6, top: 3),
    child: Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

  Widget _contactTile(int index) {
    final contact = _contacts[index];
    return Container(
      margin: EdgeInsets.only(top: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border.withValues(alpha: .75)),
      ),
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsetsDirectional.only(start: 10, end: 5),
        leading: CircleAvatar(
          radius: 19,
          backgroundColor: AppColors.iconBackground,
          child: Icon(
            Icons.person_outline_rounded,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
        ),
        title: Text(
          contact.name,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          contact.phone,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        trailing: IconButton(
          tooltip: 'إزالة الصاحب',
          onPressed: () => setState(() => _contacts.removeAt(index)),
          style: IconButton.styleFrom(
            backgroundColor: Color(0xFFF8EEEE),
            foregroundColor: Color(0xFFB76F61),
          ),
          icon: Icon(Icons.delete_outline_rounded, size: 19),
        ),
      ),
    );
  }

  Widget _callCountTile(int index) {
    final contact = _contacts[index];
    return Container(
      margin: EdgeInsets.only(top: 5),
      padding: EdgeInsetsDirectional.only(start: 12, end: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: .75)),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          contact.name,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          'عدد محاولات الاتصال',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              visualDensity: VisualDensity.compact,
              onPressed: contact.calls <= 1
                  ? null
                  : () => _setCalls(index, contact.calls - 1),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.iconBackground,
                foregroundColor: Theme.of(context).colorScheme.primary,
                disabledBackgroundColor: AppColors.iconBackground.withValues(
                  alpha: .55,
                ),
              ),
              icon: Icon(Icons.remove_rounded, size: 18),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 9),
              child: Text(
                '${contact.calls}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            IconButton.filledTonal(
              visualDensity: VisualDensity.compact,
              onPressed: contact.calls >= 3
                  ? null
                  : () => _setCalls(index, contact.calls + 1),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.iconBackground,
                foregroundColor: Theme.of(context).colorScheme.primary,
                disabledBackgroundColor: AppColors.iconBackground.withValues(
                  alpha: .55,
                ),
              ),
              icon: Icon(Icons.add_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  void _setCalls(int index, int calls) => setState(() {
    _contacts[index] = FajrLocalContact(
      id: _contacts[index].id,
      name: _contacts[index].name,
      phone: _contacts[index].phone,
      calls: calls,
    );
  });

  Future<void> _addContact() async {
    try {
      final selected = await widget.platform.pickContact();
      if (selected == null || !mounted) return;
      if (_contacts.any((contact) => contact.phone == selected.phone)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(_featureSnackBar('الرقم موجود بالفعل في القائمة.'));
        return;
      }
      setState(() => _contacts.add(selected));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(_featureSnackBar('تعذر فتح جهات الاتصال: $error'));
      }
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _setPrayerTime() async {
    try {
      final time = await widget.onCalculatePrayerTime(_prayer);
      if (mounted) setState(() => _time = time);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          _featureSnackBar(error.toString().replaceFirst('Exception: ', '')),
        );
      }
    }
  }

  Future<void> _previewPrayerTimes() async {
    try {
      final times = await widget.onCalculatePrayerTimes();
      if (!mounted) return;
      setState(() => _allPrayerTimes = times);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        _featureSnackBar(error.toString().replaceFirst('Exception: ', '')),
      );
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(_featureSnackBar('اكتب اسمًا لهذه القائمة.'));
      return;
    }
    if (_days.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(_featureSnackBar('حدّد يومًا واحدًا على الأقل.'));
      return;
    }
    setState(() => _busy = true);
    final id =
        widget.initial?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    Navigator.pop(
      context,
      FajrLocalList(
        id: id,
        name: _name.text.trim(),
        prayerName: _prayer,
        allPrayers: _allPrayers,
        hour: _time.hour,
        minute: _time.minute,
        weekDays: _days.toList()..sort(),
        contacts: _contacts,
        enabled: _enabled,
        intervalMinutes: _interval,
      ),
    );
  }
}

SnackBar _featureSnackBar(String message) => SnackBar(
  behavior: SnackBarBehavior.floating,
  backgroundColor: AppColors.primary,
  elevation: 6,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
  content: Row(
    children: [
      Icon(Icons.info_outline_rounded, color: AppColors.gold, size: 20),
      SizedBox(width: 10),
      Expanded(
        child: Text(
          message,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    ],
  ),
);

class _IslamicPatternPainter extends CustomPainter {
  const _IslamicPatternPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;
    const spacingX = 60.0;
    const spacingY = 54.0;
    for (var row = -1; row < size.height / spacingY + 1; row++) {
      final y = row * spacingY;
      for (var column = -1; column < size.width / spacingX + 1; column++) {
        final x = column * spacingX + (row.isEven ? 0 : spacingX / 2);
        final center = Offset(x, y);
        for (var petal = 0; petal < 4; petal++) {
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(petal * math.pi / 2);
          final leaf = Path()
            ..moveTo(0, 0)
            ..cubicTo(-5, -8, -13, -12, 0, -23)
            ..cubicTo(13, -12, 5, -8, 0, 0);
          canvas.drawPath(leaf, paint);
          canvas.restore();
        }
        final diamond = Path()
          ..moveTo(center.dx, center.dy - 3)
          ..lineTo(center.dx + 3, center.dy)
          ..lineTo(center.dx, center.dy + 3)
          ..lineTo(center.dx - 3, center.dy)
          ..close();
        canvas.drawPath(diamond, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IslamicPatternPainter oldDelegate) =>
      oldDelegate.color != color;
}
