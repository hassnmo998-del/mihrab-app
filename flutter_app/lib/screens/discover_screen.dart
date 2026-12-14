import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/app_file_launcher.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../presentation/widgets/mihrab_responsive.dart';
import '../services/audio_upload_queue_manager.dart';
import '../services/data_service.dart';
import '../services/lesson_audio_service.dart';
import '../services/lesson_schedule.dart';
import '../services/sync/discover_search.dart';
import '../services/telegram_media_resolver.dart';
import '../widgets/qr_dialogs.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'discover/dialogs/discover_event_dialog.dart';
import 'discover/discover_navigation.dart';
import 'discover/lesson_audio_import_flow.dart';
import 'discover/sheikh_live_lesson_screen.dart';
import 'discover/widgets/discover_archive_card.dart';
import 'discover/widgets/discover_dome_tabs.dart';
import 'discover/widgets/discover_filter_sheets.dart';
import 'discover/widgets/discover_lesson_card.dart';
import 'discover/widgets/mosque_donations_view.dart';

/// شاشة الفعاليات الجديدة بتصميم محراب الزجاجي المضيء:
/// - 3 صفحات متصلة بالتمرير العرضي (PageView):
///   0 = مجالس العلم العامة
///   1 = الدروس المسجلة
///   2 = التبرع للمساجد (يُدخل إليها أيضاً مباشرة من زر القلب النابض في الشريط العلوي)
/// - شريط القبة المسطحة المفتوح للأسفل يفصل بين «مجالس العلم» و«الدروس المسجلة»،
///   وعند الوصول لصفحة التبرع لا يضيء أي قسم منهما.
class DiscoverScreen extends StatefulWidget {
  final VoidCallback onOpenScanner;

  const DiscoverScreen({super.key, required this.onOpenScanner});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  late final PageController _pageController;
  final ScrollController _outerScrollController = ScrollController();
  int _currentPage = DiscoverNavigation.lessonsPage;
  int _previousPage = DiscoverNavigation.lessonsPage;
  int? _animatingTargetPage;

  // فلاتر مؤقتة في الذاكرة فقط (تعود للوضع الافتراضي عند إعادة فتح التطبيق)
  String _selectedFilter = 'all';
  String _selectedArchiveSheikh = 'all';
  String _selectedArchiveMosque = 'all';
  String _archiveSortType = 'newest';
  String _archiveMediaFilter = 'all';

  Timer? _clockTimer;

  // بحث مجالس العلم (يُفتح بأيقونة البحث أسفل العنوان، ويختفي عند النقر خارجه وهو فارغ)
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  Timer? _searchDebounce;
  String _searchQuery = '';
  bool _searching = false;
  bool _searchFailed = false;

  // بحث صفحة التبرع (فوق القبة الثابتة)
  final TextEditingController _donationSearchCtrl = TextEditingController();
  final FocusNode _donationSearchFocus = FocusNode();
  bool _donationSearchOpen = false;
  Timer? _donationSearchDebounce;
  String _donationSearchQuery = '';
  bool _donationSearching = false;
  bool _donationSearchFailed = false;

  late final DataService _data;

  // مشغّل الدروس على مستوى التطبيق
  final LessonAudioService _lesson = LessonAudioService.instance;
  String? get _activeAudioId => _lesson.activeEventId;
  bool get _isPlaying => _lesson.isPlaying;
  Duration get _position => _lesson.position;
  Duration get _duration => _lesson.duration;
  double get _playbackRate => _lesson.rate;
  Position? _currentPosition;

  @override
  void initState() {
    super.initState();
    _data = Provider.of<DataService>(context, listen: false);
    final initial = DiscoverNavigation.requestedPage.value ?? DiscoverNavigation.lessonsPage;
    DiscoverNavigation.requestedPage.value = null;
    _currentPage = initial.clamp(0, 2);
    _previousPage = _currentPage;
    DiscoverNavigation.currentPage.value = _currentPage;
    _pageController = PageController(initialPage: _currentPage);
    DiscoverNavigation.requestedPage.addListener(_handleExternalPageRequest);
    _donationSearchCtrl.addListener(_onDonationSearchChanged);

    _determinePosition();
    _lesson.addListener(_onLessonChanged);
    _lesson.onError = _showLessonError;
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  void _handleExternalPageRequest() {
    final target = DiscoverNavigation.requestedPage.value;
    if (target == null || !mounted) return;
    DiscoverNavigation.requestedPage.value = null;
    _goToPage(target.clamp(0, 2));
  }

  double _currentPageProgress() {
    if (_pageController.hasClients && _pageController.positions.length == 1) {
      return _pageController.page ?? _currentPage.toDouble();
    }
    return _currentPage.toDouble();
  }

  void _goToPage(int index) {
    if (index == _currentPage) return;
    _collapseSearchIfEmpty();
    _collapseDonationSearchIfEmpty();
    setState(() {
      _previousPage = _currentPage;
      _currentPage = index;
      _animatingTargetPage = index;
    });
    DiscoverNavigation.currentPage.value = index;
    if (_pageController.hasClients) {
      _pageController
          .animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      )
          .whenComplete(() {
        if (mounted && _animatingTargetPage == index) {
          _animatingTargetPage = null;
        }
      });
    } else {
      _animatingTargetPage = null;
    }
    if (_outerScrollController.hasClients && _outerScrollController.offset > 0) {
      _outerScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onLessonChanged() {
    if (mounted) setState(() {});
  }

  void _showLessonError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    DiscoverNavigation.requestedPage.removeListener(_handleExternalPageRequest);
    _pageController.dispose();
    _outerScrollController.dispose();
    _clockTimer?.cancel();
    _lesson.removeListener(_onLessonChanged);
    if (_lesson.onError == _showLessonError) _lesson.onError = null;
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _donationSearchDebounce?.cancel();
    _donationSearchCtrl.removeListener(_onDonationSearchChanged);
    _donationSearchCtrl.dispose();
    _donationSearchFocus.dispose();
    scheduleMicrotask(() {
      DiscoverNavigation.currentPage.value = DiscoverNavigation.lessonsPage;
      _data.clearDiscoverSearch();
    });
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen && _searchCtrl.text.trim().isEmpty) {
        _searchFocus.unfocus();
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _collapseSearchIfEmpty() {
    if (_searchOpen && _searchCtrl.text.trim().isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  /// كل حرف: فلترة فورية على ما في الجهاز. وبعد توقف الكتابة: سؤال الخادم.
  void _onSearchChanged(String text) {
    _searchDebounce?.cancel();
    final q = text.trim();
    setState(() {
      _searchQuery = DiscoverSearch.isSearchable(q) ? q : '';
      if (_searchQuery.isEmpty) {
        _searching = false;
        _searchFailed = false;
      }
    });
    if (_searchQuery.isEmpty) {
      _data.clearDiscoverSearch();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final asked = _searchQuery;
      setState(() {
        _searching = true;
        _searchFailed = false;
      });
      final ok = await _data.searchDiscover(asked);
      if (!mounted || _searchQuery != asked) return;
      setState(() {
        _searching = false;
        _searchFailed = !ok;
      });
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _onSearchChanged('');
    _collapseSearchIfEmpty();
  }

  void _toggleDonationSearch() {
    setState(() {
      _donationSearchOpen = !_donationSearchOpen;
      if (!_donationSearchOpen && _donationSearchCtrl.text.trim().isEmpty) {
        _donationSearchFocus.unfocus();
      }
    });
    if (_donationSearchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _donationSearchFocus.requestFocus();
      });
    }
  }

  void _collapseDonationSearchIfEmpty() {
    if (_donationSearchOpen && _donationSearchCtrl.text.trim().isEmpty) {
      _donationSearchFocus.unfocus();
      setState(() => _donationSearchOpen = false);
    }
  }

  void _onDonationSearchChanged() {
    _donationSearchDebounce?.cancel();
    final text = _donationSearchCtrl.text.trim();
    final searchable = DiscoverSearch.isSearchable(text);
    setState(() {
      _donationSearchQuery = text;
      if (!searchable) {
        _donationSearching = false;
        _donationSearchFailed = false;
      }
    });
    if (!searchable) {
      _data.clearDiscoverSearch();
      return;
    }
    _donationSearchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final asked = text;
      setState(() {
        _donationSearching = true;
        _donationSearchFailed = false;
      });
      final ok = await _data.searchDiscover(asked);
      if (!mounted || _donationSearchQuery != asked) return;
      setState(() {
        _donationSearching = false;
        _donationSearchFailed = !ok;
      });
    });
  }

  Future<void> _determinePosition() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition();
        if (!mounted) return;
        _currentPosition = pos;
        final data = Provider.of<DataService>(context, listen: false);
        await data.refreshDiscoverEvents(
          latitude: pos.latitude,
          longitude: pos.longitude,
        );
        if (!mounted) return;
        final events = data.getCommunityEvents();
        for (var e in events) {
          e.distanceMeters = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            e.latitude,
            e.longitude,
          );
        }
        setState(() {});
      }
    } catch (_) {}
  }

  Future<void> _refreshAll(DataService data) async {
    await data.syncWithSupabase();
    await data.refreshDiscoverEvents(
      latitude: _currentPosition?.latitude,
      longitude: _currentPosition?.longitude,
    );
  }

  void _playOrPause(CommunityEvent ev) => _lesson.playOrPause(ev);
  void _stopAndClosePlayer() => _lesson.stop();
  void _seekRelative(int seconds) => _lesson.seekRelative(seconds);
  void _cyclePlaybackRate() => _lesson.cycleRate();

  Future<void> _openAttachment(CommunityEvent ev, AppAttachmentInfo info) async {
    final source = ev.videoRecordUrl;
    if (source == null || source.trim().isEmpty) return;

    if (info.type == AppAttachmentType.video && _activeAudioId != null) {
      _stopAndClosePlayer();
    }
    if (mounted) await AppFileLauncher.open(context, source);
  }

  void _showAskQuestionDialog(BuildContext context, CommunityEvent ev, DataService data) {
    final questionCtrl = TextEditingController();
    final existingQuestions = data.getCurrentEventQuestions(ev);
    final remainingQuestions = ev.maxQuestions - existingQuestions.length;

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primaryColor = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

        return MihrabGlassSheetContainer(
          title: 'طرح سؤال مجهول',
          icon: Icons.help_outline_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${ev.title} (${ev.organizerName})',
                style: AppTypography.font(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'سيظهر سؤالك للشيخ في شاشة الدرس دون اسمك أو أي بيانات شخصية.',
                style: AppTypography.font(
                  fontSize: 12.2,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: questionCtrl,
                maxLines: 3,
                maxLength: 250,
                style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                decoration: adminInputDecoration(
                  ctx,
                  label: 'سؤالك',
                  hint: 'اكتب سؤالك هنا بوضوح وإيجاز...',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'الأسئلة المتبقية المتاحة لهذا الدرس: $remainingQuestions من ${ev.maxQuestions}',
                style: AppTypography.font(
                  fontSize: 11.8,
                  color: primaryColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'إلغاء',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              onPressed: () {
                final text = questionCtrl.text.trim();
                if (text.isEmpty) return;
                data.submitEventQuestion(ev.id, text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'تم إرسال سؤالك بنجاح، سيظهر للشيخ عند بدء الدرس',
                    ),
                    backgroundColor: primaryColor,
                  ),
                );
              },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: Text(
                'إرسال السؤال',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _handleAnnounceLesson({
    required BuildContext context,
    required DataService data,
    required ActiveSession? effectiveSheikhSession,
    required ActiveSession? effectiveAdminSession,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    void openSheikhScanner() {
      showDialog(
        context: context,
        builder: (ctx) => UniversalQrScannerDialog(
          title: 'اعتماد الشيخ لإعلان درس عام',
          hintText: 'امسح باركود بطاقة الشيخ الخاصة بك للبدء في إعلان دروسك العامة',
          onCodeScanned: (code) async {
            Navigator.pop(ctx);
            final verified = await data.verifyCode(code);
            if (verified != null && data.branchOfSession(verified) == 'female') {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('إعلان الدروس العامة من هذه الشاشة غير متاح للقسم النسائي.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            } else if (verified != null) {
              if (verified.role == 'sheikh') {
                if (context.mounted) {
                  DiscoverEventDialog.showSheikhAddPublicEventModal(context, data, verified);
                }
              } else if (verified.role == 'mosque_admin') {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('هذا الباركود لمدير مسجد. تم فتح نافذة الإعلان لإدارة المسجد.'),
                      backgroundColor: primaryColor,
                    ),
                  );
                  DiscoverEventDialog.showAdminAddPublicEventModal(context, data, verified);
                }
              } else {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('عذراً، هذا الباركود غير معتمد لإعلان الدروس العامة.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            } else {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('رمز غير صحيح أو غير مسجل في النظام.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
        ),
      );
    }

    if (effectiveSheikhSession != null) {
      DiscoverEventDialog.showSheikhAddPublicEventModal(context, data, effectiveSheikhSession);
    } else if (effectiveAdminSession != null) {
      showMihrabGlassSheet<void>(
        context: context,
        builder: (choiceCtx) {
          final isDark = Theme.of(choiceCtx).brightness == Brightness.dark;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
          return MihrabGlassSheetContainer(
            title: 'نوع إعلان الدرس',
            icon: Icons.campaign_outlined,
            body: Text(
              'أنت مسجل حالياً بحساب إدارة المسجد. هل تود إعلان الدرس بصفتك إدارة المسجد، أم مسح باركود بطاقة الشيخ لإعلانه كشيخ؟',
              style: AppTypography.font(
                fontSize: 13.5,
                height: 1.55,
                color: textSecondary,
              ),
            ),
            actions: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor.withValues(alpha: 0.45)),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: () {
                  Navigator.pop(choiceCtx);
                  DiscoverEventDialog.showAdminAddPublicEventModal(
                    context,
                    data,
                    effectiveAdminSession,
                  );
                },
                child: Text(
                  'إعلان كإدارة مسجد',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                onPressed: () {
                  Navigator.pop(choiceCtx);
                  openSheikhScanner();
                },
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                label: Text(
                  'مسح باركود الشيخ',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      );
    } else {
      openSheikhScanner();
    }
  }

  Future<void> _confirmDeleteUpcomingEvent(
    BuildContext context,
    DataService data,
    CommunityEvent ev,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الدرس',
      message: 'هل أنت متأكد من حذف درس "${ev.title}"؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف نهائياً',
    );
    if (confirmed == true) {
      data.deleteCommunityEvent(ev.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.currentSession;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final bottomInset = isCompact ? 92.0 : 28.0;

    final adminSession = data.getSessionForRole('mosque_admin');
    final sheikhSession = data.getSessionForRole('sheikh');
    final effectiveSheikhSession =
        (session != null && session.role == 'sheikh') ? session : sheikhSession;
    final effectiveAdminSession =
        (session != null && session.role == 'mosque_admin') ? session : adminSession;
    final canManageEvents =
        effectiveSheikhSession != null || effectiveAdminSession != null;

    // فرع المستخدم: الزائر بلا جلسة يُعامل كفرع الرجال، فلا يظهر له شيء نسائي
    final viewerBranch = data.branchOfSession(session);
    final isFemaleViewer = viewerBranch == 'female';

    /// هل هذا الدرس يخص الشيخ المسجّل بنفسه (لإظهار «درسك» وإدارة دروسه الخاصة فقط)؟
    bool isOwnSheikhLesson(CommunityEvent e) {
      if (effectiveSheikhSession == null) return false;
      if (data.branchOfMosque(e.mosqueId) != viewerBranch) return false;
      if (data.branchOfSession(effectiveSheikhSession) != viewerBranch) return false;
      if (e.involvesSheikh(
        sheikhId: effectiveSheikhSession.sheikhId,
        name: effectiveSheikhSession.name,
      )) {
        return true;
      }
      return effectiveSheikhSession.mosqueId == e.mosqueId &&
          effectiveSheikhSession.name.trim() == e.organizerName.trim();
    }

    /// ملكية الفعالية محصورة داخل نفس الفرع وتراعي جلستي الإدارة والمشيخة معاً:
    /// فمدير المسجد الذي لديه أيضاً بطاقة شيخ محفوظة يملك صلاحية إدارة وتسجيل دروس مسجده.
    bool ownsEvent(CommunityEvent e) {
      if (!canManageEvents) return false;
      if (data.branchOfMosque(e.mosqueId) != viewerBranch) return false;
      if (effectiveAdminSession != null &&
          data.branchOfSession(effectiveAdminSession) == viewerBranch &&
          effectiveAdminSession.mosqueId == e.mosqueId) {
        return true;
      }
      return isOwnSheikhLesson(e);
    }

    /// الدروس القادمة: النساء يرين الفعاليات العائلية (المختلطة) ودروس قسمهن،
    /// والرجال لا يرون أي شيء صادراً عن قسم نسائي ولا أي درس موجَّه للنساء.
    bool isUpcomingVisible(CommunityEvent e) {
      final eventBranch = data.branchOfMosque(e.mosqueId);
      if (isFemaleViewer) {
        if (eventBranch == 'female') return true;
        return e.targetAudience == 'general';
      }
      if (eventBranch == 'female') return false;
      return e.targetAudience == 'male' || e.targetAudience == 'general';
    }

    /// الأرشيف غير متماثل بشكل مقصود: للنساء أن يسمعن تسجيلات دروس الرجال،
    /// وللرجال لا يظهر أي تسجيل صادر عن قسم نسائي أو موجَّه للنساء.
    bool isArchiveVisible(CommunityEvent e) {
      if (isFemaleViewer) return true;
      if (data.branchOfMosque(e.mosqueId) == 'female') return false;
      return e.targetAudience == 'male' || e.targetAudience == 'general';
    }

    final everyEvent = data.getCommunityEvents();
    final now = LessonSchedule.clock();
    final searchActive = _searchQuery.isNotEmpty;

    final mosquesById = <String, Mosque>{
      for (final m in data.getMosques()) m.id: m,
    };

    bool matchesSearch(CommunityEvent e) =>
        !searchActive ||
        DiscoverSearch.matchesEvent(e, mosquesById[e.mosqueId], _searchQuery);

    // ── مجالس العلم القادمة ──
    final activeUpcomingEvents = everyEvent
        .where((e) => isUpcomingVisible(e) || ownsEvent(e))
        .where(matchesSearch)
        .where((e) => e.isActive && e.eventStatus != 'archived' && LessonSchedule.isListed(e, now))
        .toList()
      ..sort((a, b) => LessonSchedule.compareBySchedule(a, b, now));

    final Map<String, String> availableCategories = {'all': 'الكل'};
    const standardCategoriesOrder = ['lesson', 'mawlid', 'tajweed', 'dhikr_circle', 'general'];
    const standardCategoryLabels = {
      'lesson': 'دروس فقه وعلم',
      'mawlid': 'مجالس الصلاة على النبي ﷺ',
      'tajweed': 'دورات التجويد',
      'dhikr_circle': 'مجالس الذكر والتلاوة',
      'general': 'محاضرات عامة',
    };
    for (final catKey in standardCategoriesOrder) {
      if (activeUpcomingEvents.any((e) => e.eventType == catKey)) {
        availableCategories[catKey] = standardCategoryLabels[catKey]!;
      }
    }
    for (final ev in activeUpcomingEvents) {
      if (ev.eventType == 'custom' && (ev.customTypeName?.trim().isNotEmpty ?? false)) {
        final name = ev.customTypeName!.trim();
        availableCategories['custom:$name'] = name;
      } else if (!standardCategoriesOrder.contains(ev.eventType) && ev.eventType != 'custom') {
        availableCategories.putIfAbsent(
          ev.eventType,
          () => (ev.customTypeName?.trim().isNotEmpty ?? false)
              ? ev.customTypeName!.trim()
              : ev.eventType,
        );
      }
    }
    if (!availableCategories.containsKey(_selectedFilter)) {
      _selectedFilter = 'all';
    }

    final upcomingEvents = activeUpcomingEvents.where((e) {
      if (_selectedFilter == 'all') return true;
      if (_selectedFilter.startsWith('custom:')) {
        return e.eventType == 'custom' &&
            e.customTypeName?.trim() == _selectedFilter.substring(7);
      }
      return e.eventType == _selectedFilter;
    }).toList();

    // ── الدروس المسجلة (بلا أي بحث نصي — فرز وتصفية منظمة فقط) ──
    final archivedAll = everyEvent
        .where(isArchiveVisible)
        .where((e) => e.eventStatus == 'archived' || e.hasAudio)
        .toList();

    final archiveSheikhNames = archivedAll
        .map((e) => e.organizerName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    final archiveMosquesMap = <String, String>{};
    for (final e in archivedAll) {
      if (e.mosqueId.isNotEmpty) {
        archiveMosquesMap[e.mosqueId] = mosquesById[e.mosqueId]?.name ?? 'مسجد';
      }
    }

    final archivedBase = archivedAll.where((e) {
      if (_selectedArchiveSheikh != 'all' &&
          e.organizerName.trim() != _selectedArchiveSheikh) {
        return false;
      }
      if (_selectedArchiveMosque != 'all' && e.mosqueId != _selectedArchiveMosque) {
        return false;
      }
      return true;
    }).toList();

    final archiveAudioCount = archivedBase.where((e) => e.hasAudio).length;

    final archivedEvents = archivedBase
        .where((e) => _archiveMediaFilter != 'audio' || e.hasAudio)
        .toList()
      ..sort((a, b) {
        if (_archiveSortType == 'oldest') {
          return a.eventDateTime.compareTo(b.eventDateTime);
        }
        return b.eventDateTime.compareTo(a.eventDateTime);
      });

    final archiveSelection = ArchiveFilterSelection(
      mediaFilter: _archiveMediaFilter,
      sheikh: _selectedArchiveSheikh,
      mosqueId: _selectedArchiveMosque,
      sortType: _archiveSortType,
    );

    String archiveFilterSummary() {
      final parts = <String>[];
      if (_archiveMediaFilter == 'audio') parts.add('صوت فقط');
      if (_selectedArchiveSheikh != 'all') parts.add(_selectedArchiveSheikh);
      if (_selectedArchiveMosque != 'all') {
        parts.add(archiveMosquesMap[_selectedArchiveMosque] ?? 'مسجد محدد');
      }
      if (_archiveSortType == 'oldest') parts.add('الأقدم أولاً');
      return parts.join(' • ');
    }

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.95, 1.2);
    // ارتفاع أدنى موحّد للرؤوس الثلاثة حتى تبقى القبة المسطحة في مكانها تماماً (0px إزاحة) عند التبديل
    final headerMinHeight = 112.0 * textScale;

    Widget buildLessonsHeader() => Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // العنوان وسطر وصف مختصر على ظهر الشاشة مباشرة ليتجانس مع باقي الصفحات
            Text(
              'مجالس العلم العامة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: isDark ? Colors.white : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'مواعيد الدروس والمجالس الشرعية في المساجد.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 12.5,
                height: 1.4,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.78)
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 10),

            // صف أزرار البحث والفرز وإعلان درس وإدارة دروسي تحت العنوان بأيقوناتها السابقة
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TapRegion(
                  groupId: 'discoverSearchGroup',
                  child: _ToolbarIconPill(
                    key: const ValueKey('discoverSearchToggle'),
                    tooltip: 'بحث في المجالس',
                    highlighted: _searchOpen || searchActive,
                    onTap: _toggleSearch,
                    child: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                _ToolbarIconPill(
                  key: const ValueKey('discoverFilterButton'),
                  tooltip: 'فرز حسب نوع الدرس',
                  highlighted: _selectedFilter != 'all',
                  showDot: _selectedFilter != 'all',
                  onTap: () async {
                    final picked = await showLessonsCategoryFilterSheet(
                      context: context,
                      categories: availableCategories,
                      selectedKey: _selectedFilter,
                    );
                    if (picked != null && mounted) {
                      setState(() => _selectedFilter = picked);
                    }
                  },
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                ),
                if (!data.isWomenMode)
                  _ToolbarActionChip(
                    key: const ValueKey('announceLessonButton'),
                    label: 'إعلان درس',
                    icon: Icons.add_rounded,
                    highlighted: true,
                    onTap: () => _handleAnnounceLesson(
                      context: context,
                      data: data,
                      effectiveSheikhSession: effectiveSheikhSession,
                      effectiveAdminSession: effectiveAdminSession,
                    ),
                  ),
                if (effectiveSheikhSession != null)
                  _ToolbarActionChip(
                    key: const ValueKey('manageMyLessonsButton'),
                    label: 'إدارة دروسي',
                    icon: Icons.settings_outlined,
                    onTap: () => DiscoverEventDialog.showManagementModal(
                      context,
                      data,
                      effectiveSheikhSession,
                    ),
                  ),
              ],
            ),

            // شريط البحث يظهر أسفل الأزرار عند النقر على أيقونة البحث، ويختفي عند النقر خارجه وهو فارغ
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: (_searchOpen || searchActive)
                  ? TapRegion(
                      groupId: 'discoverSearchGroup',
                      onTapOutside: (_) => _collapseSearchIfEmpty(),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              key: const ValueKey('discoverSearchField'),
                              controller: _searchCtrl,
                              focusNode: _searchFocus,
                              onChanged: _onSearchChanged,
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                hintText: 'ابحث عن مسجد أو مدينة أو درس (مثل: حلب)',
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                ),
                                suffixIcon: _searchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded, size: 18),
                                        tooltip: 'مسح البحث',
                                        onPressed: _clearSearch,
                                      )
                                    : null,
                                filled: true,
                                fillColor: MihrabGlass.cardFill(context),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: MihrabGlass.glowingBorder(context),
                                    width: 1.2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: MihrabGlass.glowingBorder(context),
                                    width: 1.2,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.primary,
                                    width: 1.6,
                                  ),
                                ),
                              ),
                            ),
                            if (_searching)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: LinearProgressIndicator(minHeight: 2),
                              )
                            else if (_searchFailed)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'تعذّر البحث في السحابة الآن؛ تُعرض النتائج المتاحة على جهازك.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              )
                            else if (searchActive)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'نتائج البحث عن «$_searchQuery»',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color: isDark ? Colors.white70 : Colors.black54,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );

    Widget buildArchiveHeader() => Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _ToolbarIconPill(
                  key: const ValueKey('archiveFilterButton'),
                  tooltip: 'فرز الدروس المسجلة',
                  highlighted: archiveSelection.activeCount > 0,
                  showDot: archiveSelection.activeCount > 0,
                  onTap: () async {
                    final result = await showArchiveFilterSheet(
                      context: context,
                      current: archiveSelection,
                      totalCount: archivedBase.length,
                      audioCount: archiveAudioCount,
                      sheikhNames: archiveSheikhNames,
                      mosquesById: archiveMosquesMap,
                    );
                    if (result != null && mounted) {
                      setState(() {
                        _archiveMediaFilter = result.mediaFilter;
                        _selectedArchiveSheikh = result.sheikh;
                        _selectedArchiveMosque = result.mosqueId;
                        _archiveSortType = result.sortType;
                      });
                    }
                  },
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'الدروس المسجلة',
                    style: AppTypography.font(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              'تسجيلات مجالس العلم للاستماع والمراجعة في أي وقت.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 12.5,
                height: 1.4,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.78)
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        );

    Widget buildDonationsHeader() => MosqueDonationsHeader(
          controller: _donationSearchCtrl,
          focusNode: _donationSearchFocus,
          isOpen: _donationSearchOpen,
          query: _donationSearchQuery,
          searching: _donationSearching,
          searchFailed: _donationSearchFailed,
          onToggleSearch: _toggleDonationSearch,
          onClearSearch: () {
            _donationSearchCtrl.clear();
            _collapseDonationSearchIfEmpty();
          },
          onCollapseSearch: _collapseDonationSearchIfEmpty,
        );

    // الهيدر العلوي المتدرّج الثابت فوق القبة: ينزلق محتواه ويتلاشى بنعومة مع التبديل
    Widget buildTopHeader() => Container(
          decoration: MihrabGlass.pageTopGradient(context),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
                  transitionBuilder: (child, animation) {
                    final isIncoming = child.key == ValueKey<int>(_currentPage);
                    // في RTL: الانتقال لصفحة أكبر (0 -> 1 -> 2) يدخل من اليسار (-x) ويخرج نحو اليمين (+x)
                    final dir = _currentPage >= _previousPage ? -1.0 : 1.0;
                    final beginOffset = isIncoming
                        ? Offset(dir * 0.14, 0)
                        : Offset(-dir * 0.14, 0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_currentPage),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: headerMinHeight),
                      child: switch (_currentPage) {
                        1 => buildArchiveHeader(),
                        2 => buildDonationsHeader(),
                        _ => buildLessonsHeader(),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    // شريط القبة المسطحة الواحد الثابت في مكانه (تنزلق إضاءته بنعومة لحظية مع _pageController)
    Widget buildStationaryDome() => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: AnimatedBuilder(
                animation: _pageController,
                builder: (context, _) => DiscoverDomeTabs(
                  pageProgress: _currentPageProgress(),
                  upcomingCount: activeUpcomingEvents.length,
                  archiveCount: archivedAll.length,
                  onSelect: _goToPage,
                ),
              ),
            ),
          ),
        );

    Widget buildLessonsListContent() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // نص يبيّن الفرز الحالي فوق الدروس إن اختار المستخدم نوعاً معيناً
            if (_selectedFilter != 'all')
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _ActiveFilterBanner(
                  label:
                      'معروض حسب: ${LessonCardFormatting.cleanCategoryLabel(availableCategories[_selectedFilter] ?? '')}',
                  onClear: () => setState(() => _selectedFilter = 'all'),
                ),
              ),

            // قائمة كروت الدروس الجديدة
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
              child: upcomingEvents.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(36),
                        child: Text(
                          searchActive
                              ? 'لا توجد مجالس تطابق «$_searchQuery»'
                              : 'لا توجد مجالس قادمة حالياً',
                          textAlign: TextAlign.center,
                          style: AppTypography.verveSubtitle(context),
                        ),
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: MihrabResponsiveGrid(
                          maxColumns: 2,
                          twoColAt: 740,
                          horizontalGap: 14,
                          verticalGap: 12,
                          children: [
                            for (final ev in upcomingEvents)
                              Builder(
                                builder: (context) {
                                  final mosque = mosquesById[ev.mosqueId];
                                  final isLive = LessonSchedule.isLive(ev, now);
                                  final isPast =
                                      !isLive && LessonSchedule.hasEnded(ev, now);
                                  final nextSession =
                                      LessonSchedule.sessionLabel(ev, now);
                                  final isCutoff =
                                      !LessonSchedule.questionsOpen(ev, now);
                                  final questions =
                                      data.getCurrentEventQuestions(ev);
                                  final remainingQ =
                                      ev.maxQuestions - questions.length;
                                  final isManager =
                                      canManageEvents && ownsEvent(ev);
                                  final isOwnerSpeaker = isOwnSheikhLesson(ev);
                                  final canRecordLesson =
                                      isManager && data.canRecordArchive;

                                  final sheikh = ev.sheikhId != null
                                      ? data
                                          .getSheikhs()
                                          .where((s) => s.id == ev.sheikhId)
                                          .firstOrNull
                                      : null;

                                  double? dist = ev.distanceMeters;
                                  if (dist == null && _currentPosition != null) {
                                    dist = Geolocator.distanceBetween(
                                      _currentPosition!.latitude,
                                      _currentPosition!.longitude,
                                      ev.latitude,
                                      ev.longitude,
                                    );
                                    ev.distanceMeters = dist;
                                  }

                                  final canAsk = ev.isQaEnabled &&
                                      !isManager &&
                                      !isPast &&
                                      !isCutoff &&
                                      remainingQ > 0;

                                  return DiscoverLessonCard(
                                    event: ev,
                                    mosque: mosque,
                                    sheikh: sheikh,
                                    now: now,
                                    distanceMeters: dist,
                                    isLive: isLive,
                                    isPast: isPast,
                                    nextSessionLabel: nextSession,
                                    canAskQuestion: canAsk,
                                    remainingQuestions: remainingQ,
                                    isCutoff: isCutoff,
                                    isManager: isManager,
                                    isOwnerSpeaker: isOwnerSpeaker,
                                    canRecordLesson: canRecordLesson,
                                    onToggleAttend: () =>
                                        data.tapAttendance(ev.id),
                                    onAskQuestion: () =>
                                        _showAskQuestionDialog(context, ev, data),
                                    onRecordLesson: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              SheikhLiveLessonScreen(event: ev),
                                        ),
                                      );
                                      if (context.mounted) setState(() {});
                                    },
                                    onImportAudio: () =>
                                        LessonAudioImportFlow.start(
                                          context,
                                          data,
                                          ev,
                                        ),
                                    onEditLesson: () => DiscoverEventDialog
                                        .showEditPublicEventModal(
                                      context,
                                      data,
                                      ev,
                                    ),
                                    onDeleteLesson: () =>
                                        _confirmDeleteUpcomingEvent(
                                          context,
                                          data,
                                          ev,
                                        ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );

    Widget buildArchiveListContent() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (archiveSelection.activeCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _ActiveFilterBanner(
                  label: 'مُفرَز حسب: ${archiveFilterSummary()}',
                  onClear: () => setState(() {
                    _archiveMediaFilter = 'all';
                    _selectedArchiveSheikh = 'all';
                    _selectedArchiveMosque = 'all';
                    _archiveSortType = 'newest';
                  }),
                ),
              ),

            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
              child: archivedEvents.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(36),
                        child: Text(
                          _archiveMediaFilter == 'audio'
                              ? 'لا توجد تسجيلات صوتية مطابقة ضمن هذا الاختيار'
                              : 'لا توجد تسجيلات في الدروس المسجلة حتى الآن',
                          textAlign: TextAlign.center,
                          style: AppTypography.verveSubtitle(context),
                        ),
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: MihrabResponsiveGrid(
                          maxColumns: 2,
                          twoColAt: 740,
                          horizontalGap: 14,
                          verticalGap: 12,
                          children: [
                            for (final ev in archivedEvents)
                              Builder(
                                builder: (context) {
                                  final isCurrentActive =
                                      _activeAudioId == ev.id;
                                  final isThisPlaying =
                                      isCurrentActive && _isPlaying;
                                  final sheikh = ev.sheikhId != null
                                      ? data
                                          .getSheikhs()
                                          .where((s) => s.id == ev.sheikhId)
                                          .firstOrNull
                                      : null;
                                  final canManageItem = _canManageArchivedEvent(
                                    ev,
                                    session,
                                    data,
                                  );

                                  return DiscoverArchiveCard(
                                    event: ev,
                                    mosque: mosquesById[ev.mosqueId],
                                    sheikh: sheikh,
                                    isCurrentActive: isCurrentActive,
                                    isThisPlaying: isThisPlaying,
                                    position: _position,
                                    duration: _duration,
                                    playbackRate: _playbackRate,
                                    canManage: canManageItem,
                                    onPlayOrPause: () => _playOrPause(ev),
                                    onSeek: (d) => _lesson.seek(d),
                                    onSeekRelative: _seekRelative,
                                    onCycleRate: _cyclePlaybackRate,
                                    onStopAndClose: _stopAndClosePlayer,
                                    onDelete: () => _confirmDeleteArchivedEvent(
                                      context,
                                      data,
                                      ev,
                                    ),
                                    onOpenAttachment: (info) =>
                                        _openAttachment(ev, info),
                                    onAttachFileOrLink: () =>
                                        _attachFileOrLinkToEvent(
                                          context,
                                          data,
                                          ev,
                                        ),
                                    onRemoveAttachment: () =>
                                        _removeAttachmentFromEvent(
                                          context,
                                          data,
                                          ev,
                                        ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );

    Widget buildDonationsListContent() => MosqueDonationsView(
          isDark: isDark,
          showHeader: false,
          externalSearchQuery: _donationSearchQuery,
          bottomPadding: bottomInset,
        );

    Widget wrapDynamicBody(String storageKey, Widget child) => ListView(
          key: PageStorageKey<String>(storageKey),
          primary: true,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 2),
          children: [child],
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          // حماية عند تضمين الشاشة داخل حاوية عمودية غير محدودة الارتفاع (مثل بعض الاختبارات)
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildTopHeader(),
              buildStationaryDome(),
              const SizedBox(height: 10),
              switch (_currentPage) {
                1 => buildArchiveListContent(),
                2 => buildDonationsListContent(),
                _ => buildLessonsListContent(),
              },
            ],
          );
        }

        // NestedScrollView ديناميكي:
        // - عند التمرير العمودي للأسفل تصعد التدرّجة والقبة مع الكروت بسلاسة كالسابق
        // - عند التمرير العرضي أو النقر تبقى القبة ثابتة في مكانها وتنزلق إضاءتها ومحيطها بنعومة
        return RefreshIndicator(
          // في NestedScrollView + PageView: السحب من الرأس يكون على depth == 0،
          // والسحب من وسط قائمة الدروس/الأرشيف/التبرع يكون على depth == 2.
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.vertical &&
              (notification.depth == 0 || notification.depth == 2),
          onRefresh: () => _refreshAll(data),
          child: NestedScrollView(
            controller: _outerScrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    buildTopHeader(),
                    buildStationaryDome(),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ],
            body: PageView(
              controller: _pageController,
              onPageChanged: (idx) {
                if (_animatingTargetPage != null && idx != _animatingTargetPage) {
                  return;
                }
                if (_currentPage != idx) {
                  _collapseSearchIfEmpty();
                  _collapseDonationSearchIfEmpty();
                  setState(() {
                    _previousPage = _currentPage;
                    _currentPage = idx;
                  });
                  DiscoverNavigation.currentPage.value = idx;
                }
              },
              children: [
                wrapDynamicBody('discover_lessons_body', buildLessonsListContent()),
                wrapDynamicBody('discover_archive_body', buildArchiveListContent()),
                wrapDynamicBody('discover_donations_body', buildDonationsListContent()),
              ],
            ),
          ),
        );
      },
    );
  }

  /// حذف عنصر من الأرشيف نهائياً
  Future<void> _confirmDeleteArchivedEvent(
    BuildContext context,
    DataService data,
    CommunityEvent ev,
  ) async {
    final mediaLabel = ev.hasVideo ? 'التسجيل المرئي' : 'التسجيل الصوتي';
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف من الدروس المسجلة',
      message:
          'هل أنت متأكد من حذف "${ev.title}" من الدروس المسجلة؟\n'
          'سيُحذف $mediaLabel لدى جميع المستخدمين ولا يمكن التراجع.',
      confirmLabel: 'حذف نهائياً',
    );
    if (confirmed == true) {
      if (_activeAudioId == ev.id) _stopAndClosePlayer();
      data.deleteCommunityEvent(ev.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف العنصر من الدروس المسجلة')),
      );
    }
  }

  bool _canManageArchivedEvent(
    CommunityEvent ev,
    ActiveSession? session,
    DataService data,
  ) {
    if (session == null) return false;
    if (session.role == 'super_admin') return true;
    if (session.role == 'sheikh') {
      if (ev.involvesSheikh(sheikhId: session.sheikhId, name: session.name)) return true;
    }
    if (session.role == 'mosque_admin' &&
        session.mosqueId != null &&
        session.mosqueId == ev.mosqueId) {
      return true;
    }
    final adminSession = data.getSessionForRole('mosque_admin');
    if (adminSession != null &&
        adminSession.mosqueId != null &&
        adminSession.mosqueId == ev.mosqueId) {
      return true;
    }
    final sheikhSession = data.getSessionForRole('sheikh');
    if (sheikhSession != null) {
      if (ev.involvesSheikh(sheikhId: sheikhSession.sheikhId, name: sheikhSession.name)) {
        return true;
      }
    }
    return false;
  }

  void _attachFileOrLinkToEvent(
    BuildContext context,
    DataService data,
    CommunityEvent ev,
  ) {
    final urlCtrl = TextEditingController();

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

        return MihrabGlassSheetContainer(
          title: 'إرفاق ملف أو رابط',
          icon: Icons.attach_file_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'اختر ملفاً من جهازك (فيديو، PDF، صوت، ملخص) أو أدخل رابطاً مباشراً:',
                style: AppTypography.font(
                  fontSize: 12.8,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                ),
                icon: const Icon(Icons.file_open_rounded, size: 19),
                label: Text(
                  'اختيار ملف من الجهاز (حتى ${MediaLimits.maxFileMbLabel} ميغابايت)',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                onPressed: () async {
                  if (kIsWeb) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('رفع الملفات متاح من تطبيق أندرويد أو ويندوز'),
                      ),
                    );
                    return;
                  }
                  try {
                    final result = await FilePicker.pickFiles(
                      type: FileType.any,
                      allowMultiple: false,
                    );
                    final picked = result?.files.single;
                    if (picked == null || picked.path == null) return;

                    final source = File(picked.path!);
                    final size = source.lengthSync();
                    if (size > MediaLimits.maxFileBytes) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'حجم الملف ${MediaLimits.formatMb(size)} ميغابايت، والحد الأقصى ${MediaLimits.maxFileMbLabel} ميغابايت',
                            ),
                            backgroundColor: Colors.redAccent[700],
                          ),
                        );
                      }
                      return;
                    }

                    final uploadsDir = Directory(
                      '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}pending_uploads',
                    );
                    await uploadsDir.create(recursive: true);
                    final copy = await source.copy(
                      '${uploadsDir.path}${Platform.pathSeparator}${DateTime.now().millisecondsSinceEpoch}_${picked.name}',
                    );
                    await data.audioUploadQueue.addToQueue(
                      eventId: ev.id,
                      title: ev.title,
                      speaker: ev.organizerName,
                      filePath: copy.path,
                      durationSeconds: 0,
                      kind: UploadKind.document,
                      fileName: picked.name,
                    );

                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'جاري رفع الملف، وسيظهر مع الدرس فور اكتمال الرفع',
                          ),
                          backgroundColor: primary,
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر اختيار الملف: $e')),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'أو رابط مباشر / سحابي',
                      style: AppTypography.font(
                        fontSize: 11.5,
                        color: textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                decoration: adminInputDecoration(
                  ctx,
                  label: 'الرابط المباشر',
                  hint: 'https://youtube.com/watch?v=... أو رابط مباشر',
                  prefixIcon: Icons.link_rounded,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'إلغاء',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              ),
              onPressed: () {
                final link = urlCtrl.text.trim();
                if (link.isNotEmpty) {
                  data.setEventVideoUrl(ev.id, link);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('تم حفظ الرابط وإرفاقه بالدرس بنجاح'),
                      backgroundColor: primary,
                    ),
                  );
                }
              },
              child: Text(
                'حفظ الرابط',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeAttachmentFromEvent(
    BuildContext context,
    DataService data,
    CommunityEvent ev,
  ) async {
    final confirm = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المرفق',
      message: 'هل أنت متأكد من إزالة هذا الملف أو الرابط من الدرس المسجّل؟',
      confirmLabel: 'نعم، إزالة',
    );

    if (confirm == true) {
      data.setEventVideoUrl(ev.id, '');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إزالة المرفق من الدرس بنجاح')),
        );
      }
    }
  }
}

/// زر أيقونة زجاجي مضيء في الشريط العلوي للشاشة (بحث / فرز بلا نص).
class _ToolbarIconPill extends StatelessWidget {
  final Widget child;
  final String tooltip;
  final bool highlighted;
  final bool showDot;
  final VoidCallback onTap;

  const _ToolbarIconPill({
    super.key,
    required this.child,
    required this.tooltip,
    required this.onTap,
    this.highlighted = false,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, highlighted: highlighted),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: MihrabGlass.glowingBorder(context, highlighted: highlighted),
                    width: highlighted ? 1.6 : 1.25,
                  ),
                ),
                child: child,
              ),
              if (showDot)
                Positioned(
                  top: -2,
                  left: -2,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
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

/// زر نص + أيقونة رشيق («إعلان درس» و«إدارة دروسي»).
class _ToolbarActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool highlighted;
  final VoidCallback onTap;

  const _ToolbarActionChip({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: highlighted),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: highlighted),
              width: highlighted ? 1.5 : 1.25,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : (highlighted ? primary : AppColors.lightTextPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط نصي خفيف فوق الدروس يبيّن الفرز المختار حالياً مع زر إلغاء سريع.
class _ActiveFilterBanner extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const _ActiveFilterBanner({required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withValues(alpha: 0.42)),
      ),
      child: Row(
        children: [
          Icon(Icons.filter_list_rounded, size: 16, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : primary,
              ),
            ),
          ),
          InkWell(
            onTap: onClear,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.close_rounded, size: 16, color: isDark ? Colors.white70 : primary),
            ),
          ),
        ],
      ),
    );
  }
}
