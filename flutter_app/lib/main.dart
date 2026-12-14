import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mobile_scanner/mobile_scanner.dart' show MobileScannerPlatform;
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'core/di/injection.dart';
import 'core/navigation/navigator_key.dart';
import 'core/theme/app_theme.dart';
import 'presentation/blocs/blocs.dart';
import 'screens/settings_screen.dart';
import 'services/data_service.dart';
import 'services/app_update_service.dart';
import 'services/update/update_background.dart';
import 'services/app_notification_service.dart';
import 'services/prefs_file_guard.dart';
import 'services/install_presence.dart';
import 'services/adhan_service.dart';
import 'services/zad_content_service.dart';
import 'widgets/update_dialog.dart';
import 'widgets/help_app_bar_button.dart';
import 'widgets/help_coach_overlay.dart';
import 'services/help_state.dart';
import 'services/developer_chat_service.dart';
import 'services/news_ticker_service.dart';
import 'widgets/code_scanner_dialog.dart';
import 'widgets/news_ticker_bar.dart';
import 'widgets/startup_moments_overlay.dart';
import 'widgets/super_admin_login_dialog.dart';
import 'widgets/app_header_date_widget.dart';
import 'widgets/donation_header_button.dart';
import 'presentation/widgets/mihrab_glass.dart';
import 'screens/discover/discover_navigation.dart';
import 'screens/discover_screen.dart';
import 'screens/discover/widgets/quran_reader_view.dart';
import 'screens/discover/widgets/islamic_zad_hub_view.dart';
import 'screens/discover/widgets/prayer_times_qibla_view.dart';
import 'screens/library/library_screen.dart';
import 'screens/student_screen.dart';
import 'screens/sheikh_screen.dart';
import 'screens/mosque_admin_screen.dart';
import 'screens/competition_screen.dart';
import 'models/models.dart';
import 'screens/onboarding/app_onboarding_screen.dart';
import 'screens/management_portal/management_portal_screen.dart';
import 'screens/cashier_screen.dart';
import 'screens/super_admin_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // قبل أي قراءة للإعدادات: ملف بتره انقطاع الكهرباء يُستعاد من نسخته المرآة (ويندوز)
  await PrefsFileGuard.init();

  // Suppress known Windows framework duplicate key-down assertions, mouse tracker assertions, and empty JSON input messages
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final exceptionStr = details.exception.toString();
    if (exceptionStr.contains('!_pressedKeys.containsKey') ||
        exceptionStr.contains('HardwareKeyboard._assertEventIsRegular') ||
        exceptionStr.contains('!_debugDuringDeviceUpdate') ||
        exceptionStr.contains('mouse_tracker.dart') ||
        exceptionStr.contains('The document is empty')) {
      return; // Known Flutter Windows engine/framework issue during pointer/keyboard tracking
    }
    if (originalOnError != null) {
      originalOnError(details);
    } else {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    final errorStr = error.toString();
    if (errorStr.contains('!_debugDuringDeviceUpdate') ||
        errorStr.contains('mouse_tracker.dart') ||
        errorStr.contains('!_pressedKeys.containsKey') ||
        errorStr.contains('HardwareKeyboard._assertEventIsRegular')) {
      return true; // Handled / Suppressed framework desktop assertion re-entrancy bug
    }
    return false;
  };

  // نسخة الويب: قارئ الـ QR يحمّل مكتبته من موقعنا (web/zxing) لا من unpkg.com
  if (kIsWeb) {
    MobileScannerPlatform.instance.setBarcodeLibraryScriptUrl('zxing/zxing-0.19.1.min.js');
  }

  // تهيئة حقن التبعيات
  await initInjection();
  final dataService = sl<DataService>();

  // قراءة الإصدار وتحميل التخزين المحلي وتهيئة الإشعارات فوراً بالتوازي بأقصى سرعة ممكنة
  await Future.wait([
    AppUpdateService.init(),
    AppNotificationService.instance.init(),
    dataService.init(),
  ]);

  // تحديث ضُغط عليه ولم يكتمل (أُغلق التطبيق، أُعيد تشغيل الجهاز): يُستكمل الآن بلا سؤال
  if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
    unawaited(UpdateBackground.initialize());
    unawaited(AppUpdateService.instance.resumePendingUpdate());
  }

  // عدّ الأجهزة التي عليها التطبيق (لوحة المشرف العام): «هذا الجهاز موجود» مرة في اليوم
  if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
    unawaited(InstallPresence.start());
  }

  // أذكار وأدعية نزلت إلى الجهاز بعد هذا الإصدار تُقرأ قبل أول عرض للتبويب
  unawaited(ZadContentService.instance.init());

  // زر «؟» ونافذة التعريف الأول: حالتهما من الجهاز، وردّ المطوّر وبريده والشريط الإخباري يُسأل عنها بصمت
  await HelpState.instance.load();
  unawaited(DeveloperChatService.refreshUnread());
  unawaited(DeveloperChatService.refreshDevInboxUnread());
  if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
    unawaited(NewsTickerService.instance.refresh());
  }

  // الأذان يُجدول من بداية التشغيل، لا عند فتح تبويب المواقيت فقط
  if (!kIsWeb) {
    unawaited(AdhanService.instance.init());
  }

  // Initialize window manager for fullscreen support (Desktop only)
  if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
    try {
      await windowManager.ensureInitialized();
      WindowOptions windowOptions = const WindowOptions(
        minimumSize: Size(800, 600),
        center: true,
        title: 'مَنَصَّة مِحْرَاب',
      );
      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.show();
        await windowManager.focus();
      });
    } catch (e) {
      debugPrint('⚠️ Window manager not available: $e');
    }
  }

  runApp(const MasjedApp());
}

class MasjedApp extends StatelessWidget {
  const MasjedApp({super.key});

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<DataService>()) {
      initInjection();
    }
    final dataService = sl<DataService>();

    return MultiBlocProvider(
      providers: [
        BlocProvider<SessionBloc>(
          create: (_) => sl<SessionBloc>()..add(const LoadSessionsEvent()),
        ),
        BlocProvider<ThemeCubit>(
          create: (_) => sl<ThemeCubit>(),
        ),
        BlocProvider<RecitationBloc>(
          create: (_) => sl<RecitationBloc>(),
        ),
        BlocProvider<TripsBloc>(
          create: (_) => sl<TripsBloc>()..add(const LoadTripsEvent()),
        ),
        BlocProvider<CoursesBloc>(
          create: (_) => sl<CoursesBloc>()..add(const LoadCoursesEvent()),
        ),
        BlocProvider<AttendanceBloc>(
          create: (_) => sl<AttendanceBloc>(),
        ),
        BlocProvider<RewardsBloc>(
          create: (_) => sl<RewardsBloc>()..add(const LoadRewardsEvent()),
        ),
        BlocProvider<CompetitionsBloc>(
          create: (_) => sl<CompetitionsBloc>()..add(const LoadCompetitionsEvent()),
        ),
      ],
      child: ChangeNotifierProvider<DataService>.value(
        value: dataService,
        child: Consumer<DataService>(
          builder: (context, data, _) {
            final effectiveThemeMode = data.isDarkMode ? ThemeMode.dark : ThemeMode.light;

            return BlocBuilder<ThemeCubit, ThemeState>(
              builder: (context, themeState) {
                // Sync globally active font family & palette for all AppTypography and AppColors calls
                AppTypography.currentFontFamily = themeState.fontFamily;
                AppColors.currentPaletteId = themeState.paletteId;
                AppColors.isDarkMode = effectiveThemeMode == ThemeMode.dark;

                return MaterialApp(
                  navigatorKey: appNavigatorKey,
                  title: 'منصة محراب - وحلقات القرآن الكريم',
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.buildTheme(
                    isDark: false,
                    paletteId: themeState.paletteId,
                    fontFamily: themeState.fontFamily,
                  ),
                  darkTheme: AppTheme.buildTheme(
                    isDark: true,
                    paletteId: themeState.paletteId,
                    fontFamily: themeState.fontFamily,
                  ),
                  themeMode: effectiveThemeMode,
                  locale: const Locale('ar'),
                  supportedLocales: const [
                    Locale('ar'),
                  ],
                  localizationsDelegates: const [
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  builder: (context, child) {
                    final mq = MediaQuery.of(context);
                    final effectiveScale = ThemeCubit.clampScaleForWidth(
                      themeState.fontScale,
                      mq.size.width,
                    );
                    return MediaQuery(
                      data: mq.copyWith(
                        textScaler: TextScaler.linear(effectiveScale),
                      ),
                      child: child!,
                    );
                  },
                  home: !data.hasCompletedOnboarding
                      ? const AppOnboardingScreen()
                      : const MainShell(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  static final ValueNotifier<String?> targetTabNotifier = ValueNotifier<String?>(null);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver, WindowListener {
  String _activeTabId = 'events';
  String _previousTabId = 'events';
  final GlobalKey<CashierScreenState> _cashierKey = GlobalKey<CashierScreenState>();
  final ScrollController _mobileBottomNavScrollController = ScrollController();
  final GlobalKey _activeMobileTabKey = GlobalKey();
  bool _isFullscreen = false;
  bool _isTogglingFullscreen = false;
  bool _sidebarCollapsed = false;
  DateTime _lastFullscreenToggle = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _updateLaunchTimer;
  final GlobalKey _helpAnchor = GlobalKey();
  Timer? _coachTimer;

  void _onTabSelected(String tabId) {
    if (tabId == 'quran') {
      _previousTabId = _activeTabId;
    }
    setState(() => _activeTabId = tabId);
    _ensureActiveMobileTabVisible();
  }

  void _ensureActiveMobileTabVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _activeMobileTabKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: 0.5,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    MainShell.targetTabNotifier.addListener(_handleTargetTabRequest);

    // استعلام الحالة الحقيقية الفعلية للنافذة في أنظمة سطح المكتب
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      windowManager.isFullScreen().then((isFull) {
        if (mounted) setState(() => _isFullscreen = isFull);
      }).catchError((_) {});
    }

    // استمع لـ F11 و Escape عالمياً بدون الحاجة لـ focus
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);

    // شاشة البداية الدائمة (وترحيب الحلة الجديدة ومشاركتها في أول فتحة فقط)،
    // وبعد إغلاقها تظهر نافذة التعريف بزر «؟» إن لم تُعرض من قبل.
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !context.read<DataService>().hasCompletedOnboarding) return;
        unawaited(
          StartupMomentsOverlay.showOnLaunch(
            context,
            onClosed: () {
              if (!mounted) return;
              _coachTimer?.cancel();
              _coachTimer = Timer(const Duration(milliseconds: 500), () {
                if (!mounted || !context.read<DataService>().hasCompletedOnboarding) return;
                HelpCoachOverlay.showIfNeeded(context, _helpAnchor);
              });
            },
          ),
        );
      });
    }

    // ── فحص التحديثات عند الإطلاق (الويب يتحدث وحده) ─────────
    if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
      // نؤخر ثانية واحدة حتى تستقر الواجهة الرئيسية أولاً
      _updateLaunchTimer = Timer(const Duration(milliseconds: 1000), _checkUpdateOnLaunch);

      // فحص دوري كل 6 ساعات: إصدار جديد يُنزَّل وحده، ونافذة التثبيت حين يجهز
      AppUpdateService.instance.startPeriodicSilentCheck(
        interval: const Duration(hours: 6),
        onReadyFound: (_) => _showInstallDialogIfReady(),
      );
      // تنزيل اكتمل والتطبيق مفتوح: نافذة التثبيت فوراً
      AppUpdateService.instance.onReadyToInstall = _showInstallSnackBar;
    }
  }

  /// عند فتح التطبيق والعودة إليه: إصدار جديد يبدأ تنزيله وحده بلا نافذة (تقدّمه في
  /// الإعدادات وشريط الإشعارات). النافذة للتثبيت فقط: الآن إن كان الملف جاهزاً، وإلا
  /// حين يكتمل ([AppUpdateService.onReadyToInstall]).
  Future<void> _checkUpdateOnLaunch() async {
    await AppUpdateService.instance.checkAndDownload();
    _showInstallDialogIfReady();
  }

  void _showInstallDialogIfReady() {
    final service = AppUpdateService.instance;
    final info = service.latestInfo;
    if (service.state != SilentUpdateState.readyToInstall || info == null) return;
    if (!service.isNewerVersion(info.version, AppUpdateService.currentVersion)) return;

    final targetContext = appNavigatorKey.currentContext ?? (mounted ? context : null);
    if (targetContext != null && targetContext.mounted) {
      UpdateDialog.show(targetContext, info, service);
    }
  }

  /// يظهر نافذة التحديث مع إشعار عند اكتمال تنزيل التحديث في الخلفية
  void _showInstallSnackBar(UpdateInfo info) {
    if (!AppUpdateService.instance.isNewerVersion(info.version, AppUpdateService.currentVersion)) {
      return;
    }
    final targetContext = appNavigatorKey.currentContext ?? (mounted ? context : null);
    if (targetContext != null && targetContext.mounted) {
      UpdateDialog.show(targetContext, info, AppUpdateService.instance);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تحديث محراب v${info.version} جاهز للتثبيت'),
        action: SnackBarAction(
          label: 'تثبيت الآن',
          onPressed: () => AppUpdateService.instance.installDownloadedUpdate(),
        ),
        duration: const Duration(seconds: 15),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    MainShell.targetTabNotifier.removeListener(_handleTargetTabRequest);
    _updateLaunchTimer?.cancel();
    _coachTimer?.cancel();
    _mobileBottomNavScrollController.dispose();
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    AppUpdateService.instance.stopPeriodicCheck(); // إلغاء المؤقت الدوري
    AppUpdateService.instance.onReadyToInstall = null;
    super.dispose();
  }

  void _handleTargetTabRequest() {
    final target = MainShell.targetTabNotifier.value;
    if (target != null && mounted) {
      _onTabSelected(target);
      MainShell.targetTabNotifier.value = null;
    }
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      return false;
    }
    if (event is! KeyDownEvent) return false;

    if (event.logicalKey == LogicalKeyboardKey.f11) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _toggleFullscreen();
      });
      return true; // استهلك الحدث ومنع تكراره
    }

    if (event.logicalKey == LogicalKeyboardKey.escape && _isFullscreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _exitFullscreen();
      });
      return true;
    }

    return false;
  }

  @override
  void onWindowEnterFullScreen() {
    if (mounted && !_isFullscreen) {
      setState(() => _isFullscreen = true);
    }
  }

  @override
  void onWindowLeaveFullScreen() {
    if (mounted && _isFullscreen) {
      setState(() => _isFullscreen = false);
    }
  }

  @override
  void onWindowMinimize() {
    if (mounted) {
      context.read<DataService>().setAppForeground(false);
    }
    PrefsFileGuard.mirrorNow();
  }

  @override
  void onWindowRestore() {
    if (mounted) {
      context.read<DataService>().setAppForeground(true);
    }
  }

  /// تبديل آمن 100% للشاشة الكاملة مع قفل العمليات المتزامنة وفحص حالة النظام الحقيقية
  Future<void> _toggleFullscreen() async {
    if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return;
    if (_isTogglingFullscreen) return; // حماية من استدعاء مكرر أثناء الانتقال

    final now = DateTime.now();
    if (now.difference(_lastFullscreenToggle).inMilliseconds < 600) {
      return; // تجاهل الضغطات المتتالية وتكرار ويندوز السريع
    }
    _lastFullscreenToggle = now;
    _isTogglingFullscreen = true;

    try {
      // قراءة الحالة الحقيقية من نظام التشغيل مباشرة لتجنب أي تعليق أو عدم تزامن
      final bool currentlyFull = await windowManager.isFullScreen();
      final bool targetState = !currentlyFull;

      await windowManager.setFullScreen(targetState);
      if (Platform.isWindows) {
        await windowManager.focus();
      }
      if (mounted) {
        setState(() => _isFullscreen = targetState);
      }
    } catch (e) {
      debugPrint('⚠️ [WindowManager] خطأ أثناء تبديل وضع ملء الشاشة: $e');
    } finally {
      // انتظار وجيز لانتهاء نظام ويندوز من تغيير نمط النوافذ وإعادة فتح القفل بأمان
      await Future.delayed(const Duration(milliseconds: 350));
      _isTogglingFullscreen = false;
    }
  }

  /// خروج فوري وآمن من وضع ملء الشاشة
  Future<void> _exitFullscreen() async {
    if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return;
    if (_isTogglingFullscreen) return;

    final now = DateTime.now();
    if (now.difference(_lastFullscreenToggle).inMilliseconds < 600) return;
    _lastFullscreenToggle = now;
    _isTogglingFullscreen = true;

    try {
      final bool currentlyFull = await windowManager.isFullScreen();
      if (currentlyFull) {
        await windowManager.setFullScreen(false);
        if (Platform.isWindows) {
          await windowManager.focus();
        }
        if (mounted) {
          setState(() => _isFullscreen = false);
        }
      }
    } catch (e) {
      debugPrint('⚠️ [WindowManager] خطأ أثناء الخروج من ملء الشاشة: $e');
    } finally {
      await Future.delayed(const Duration(milliseconds: 350));
      _isTogglingFullscreen = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        final data = context.read<DataService>();
        final resumedFromBackground = !data.isForeground;
        data.setAppForeground(true);
        // إن عاد من خلفية فقد أطلقت setAppForeground المزامنة؛ وإن عاد من inactive عابر
        // (نافذة نظام أو إشعار) فلا نعيد الطلب إلا إذا كان متأخراً
        if (!resumedFromBackground) {
          data.syncIfStale(const Duration(seconds: 30));
        }
        // فحص التحديثات فور العودة للتطبيق لضمان تنبيه المستخدم
        _checkUpdateOnLaunch();
        // تمديد جدول منبّهات الأذان أسبوعين من اليوم
        AdhanService.instance.rescheduleNativeAlarms();
        InstallPresence.onResumed();
        unawaited(DeveloperChatService.refreshUnread());
        unawaited(DeveloperChatService.refreshDevInboxUnread());
        unawaited(NewsTickerService.instance.refresh(countImpression: false));
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (mounted) {
        context.read<DataService>().setAppForeground(false);
      }
      // التطبيق يُصغَّر أو يُغلق: تُحدَّث النسخة المرآة لملف الإعدادات الآن (ويندوز)
      PrefsFileGuard.mirrorNow();
    } else {
      // inactive: نافذة نظام أو تبديل عابر — نحفظ المرآة بلا قطع الاشتراك اللحظي
      PrefsFileGuard.mirrorNow();
    }
  }

  void _handleSessionUnlocked(ActiveSession session) {
    setState(() {
      switch (session.role) {
        case 'student':
          _activeTabId = 'student';
          break;
        case 'sheikh':
          _activeTabId = 'sheikh';
          break;
        case 'mosque_admin':
          _activeTabId = 'mosque_admin';
          break;
        case 'cashier':
          _activeTabId = 'cashier';
          break;
        case 'super_admin':
          Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen()));
          break;
        default:
          _activeTabId = 'events';
      }
    });
  }

  void _openScanner({String? targetRole}) {
    // Context-Aware Scanning: If user is in the Cashier tab, trigger cashier identification instead of login
    if (_activeTabId == 'cashier') {
      _cashierKey.currentState?.openScanner();
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => CodeScannerDialog(
        targetRole: targetRole,
        onSessionUnlocked: (session) {
          _handleSessionUnlocked(session);
        },
      ),
    );
  }

  void _showSuperAdminLogin() {
    final data = context.read<DataService>();

    // إذا كان الجهاز محفوظاً كمصادَق، ننتقل فوراً بدون طلب بيانات
    if (data.isSuperAdminAuthenticated) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen()));
      return;
    }

    showDialog<bool>(
      context: context,
      builder: (_) => SuperAdminLoginDialog(onLogin: data.superAdminLoginAsync),
    ).then((loggedIn) {
      if (loggedIn == true && mounted) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SuperAdminScreen()));
      }
    });
  }

  void _openDonations() {
    setState(() {
      _activeTabId = 'events';
    });
    DiscoverNavigation.requestedPage.value = DiscoverNavigation.donationsPage;
    _ensureActiveMobileTabVisible();
  }

  List<_ShellTab> _getVisibleTabs(DataService data, {required bool isCompact}) {
    final session = data.currentSession;
    final isManagement = data.appMode == 'management' || data.appMode == 'admin';
    final hasMosqueAdmin = data.hasRole('mosque_admin');
    final hasSheikh = data.hasRole('sheikh');
    final hasCashier = data.hasRole('cashier');
    final hasStudent = data.hasRole('student');
    final bottomInset = isCompact ? 86.0 : 16.0;

    final tabs = <_ShellTab>[];

    // 1. Events & Donations tab (Default first tab)
    tabs.add(_ShellTab(
      id: 'events',
      label: 'الفعاليات والتبرع',
      shortLabel: 'الفعاليات',
      icon: Icons.campaign_outlined,
      activeIcon: Icons.campaign_rounded,
      widget: DiscoverScreen(onOpenScanner: _openScanner),
    ));

    // 2. Holy Quran section
    tabs.add(_ShellTab(
      id: 'quran',
      label: 'القرآن الكريم',
      shortLabel: 'القرآن',
      icon: Icons.auto_stories_outlined,
      activeIcon: Icons.auto_stories_rounded,
      widget: Padding(
        padding: EdgeInsets.only(bottom: isCompact ? 76.0 : 0.0),
        child: QuranReaderView(
          isDark: Theme.of(context).brightness == Brightness.dark,
          onExit: () => setState(() => _activeTabId = _previousTabId),
        ),
      ),
    ));

    // 3. Islamic Content / Ruqyah / Athkar
    tabs.add(_ShellTab(
      id: 'islamic_zad',
      label: 'الأذكار والرقية',
      shortLabel: 'الأذكار',
      icon: Icons.favorite_outline,
      activeIcon: Icons.favorite_rounded,
      widget: IslamicZadHubView(
        isDark: Theme.of(context).brightness == Brightness.dark,
        bottomPadding: bottomInset,
        onRefresh: () => Future.wait([data.syncWithSupabase(), ZadContentService.instance.sync()]),
      ),
    ));

    // 4. Comprehensive Islamic Library (المكتبة الشاملة)
    tabs.add(_ShellTab(
      id: 'library',
      label: 'المكتبة الشاملة',
      shortLabel: 'المكتبة',
      icon: Icons.local_library_outlined,
      activeIcon: Icons.local_library_rounded,
      widget: LibraryScreen(
        isDark: Theme.of(context).brightness == Brightness.dark,
        bottomPadding: bottomInset,
      ),
    ));

    // 5. Adhan & Prayer Times
    tabs.add(_ShellTab(
      id: 'prayer_times',
      label: 'الأذان ومواقيت الصلاة',
      shortLabel: 'الأذان',
      icon: Icons.access_time_filled_outlined,
      activeIcon: Icons.access_time_filled_rounded,
      widget: RefreshIndicator(
        onRefresh: () => data.syncWithSupabase(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          child: PrayerTimesQiblaView(
            isDark: Theme.of(context).brightness == Brightness.dark,
            bottomPadding: bottomInset,
          ),
        ),
      ),
    ));

    // 6. Mosque Admin tab
    if (isManagement || hasMosqueAdmin) {
      tabs.add(_ShellTab(
        id: 'mosque_admin',
        label: 'إدارة المسجد',
        shortLabel: 'المسجد',
        icon: Icons.mosque_outlined,
        activeIcon: Icons.mosque,
        widget: MosqueAdminScreen(
          session: data.getSessionForRole('mosque_admin') ?? session,
          bottomPadding: bottomInset,
        ),
      ));
    }

    // 7. Sheikh tab
    if (isManagement || hasMosqueAdmin || hasSheikh) {
      tabs.add(_ShellTab(
        id: 'sheikh',
        label: 'إدارة الحلقة',
        shortLabel: 'الحلقة',
        icon: Icons.menu_book_outlined,
        activeIcon: Icons.menu_book,
        widget: SheikhScreen(
          session: data.getSessionForRole('sheikh') ?? session,
          bottomPadding: bottomInset,
        ),
      ));
    }

    // 8. Student tab
    if (isManagement || hasStudent) {
      final studentCount = data.getStudentSessions().length;
      final label = studentCount > 1 ? 'ملفات الأبناء' : 'تفاصيل الطالب';
      final shortLabel = studentCount > 1 ? 'الأبناء' : 'الطالب';
      tabs.add(_ShellTab(
        id: 'student',
        label: label,
        shortLabel: shortLabel,
        icon: Icons.school_outlined,
        activeIcon: Icons.school,
        widget: StudentScreen(
          session: data.getSessionForRole('student') ?? session,
          bottomPadding: bottomInset,
        ),
      ));
    }

    // 9. Rankings
    if (isManagement || hasMosqueAdmin || hasSheikh || hasStudent) {
      tabs.add(_ShellTab(
        id: 'rankings',
        label: 'لوحة الترتيب',
        shortLabel: 'الأبطال',
        icon: Icons.emoji_events_outlined,
        activeIcon: Icons.emoji_events,
        widget: CompetitionScreen(bottomPadding: bottomInset),
      ));
    }

    // 10. Cashier tab
    if (isManagement || hasMosqueAdmin || hasCashier) {
      tabs.add(_ShellTab(
        id: 'cashier',
        label: 'صراف الجوائز',
        shortLabel: 'الصراف',
        icon: Icons.point_of_sale_outlined,
        activeIcon: Icons.point_of_sale,
        widget: CashierScreen(
          key: _cashierKey,
          bottomPadding: bottomInset,
        ),
      ));
    }

    // 11. Authorization Portal tab
    if (!isManagement) {
      tabs.add(_ShellTab(
        id: 'portal',
        label: 'بوابة الإدارة والتفويض',
        shortLabel: 'بوابة الإدارة',
        icon: Icons.security_outlined,
        activeIcon: Icons.security_rounded,
        widget: ManagementPortalScreen(
          bottomPadding: bottomInset,
          onNavigateToTab: (tabIdx) {
            if (tabIdx == 1) {
              _onTabSelected('mosque_admin');
            } else if (tabIdx == 2) {
              _onTabSelected('sheikh');
            } else if (tabIdx == 3) {
              _onTabSelected('student');
            } else if (tabIdx == 5) {
              _onTabSelected('cashier');
            }
          },
          onSessionUnlocked: (unlockedSession) {
            _handleSessionUnlocked(unlockedSession);
          },
        ),
      ));
    }

    return tabs;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 600;

    final visibleTabs = _getVisibleTabs(data, isCompact: isCompact);
    int currentIdx = visibleTabs.indexWhere((t) => t.id == _activeTabId);
    if (currentIdx == -1) {
      currentIdx = 0;
      _activeTabId = visibleTabs.first.id;
    }

    final compactActionStyle = isCompact
        ? const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: WidgetStatePropertyAll(Size(36, 36)),
          )
        : null;

    final titleBlock = Column(
      key: const ValueKey('headerTitleBlock'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: ListenableBuilder(
                listenable: HelpState.instance,
                builder: (context, _) {
                  final devUnread = HelpState.instance.devInboxUnreadCount;
                  return GestureDetector(
                    onLongPress: _showSuperAdminLogin,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Text(
                          'مَنَصَّة مِحْرَاب',
                          style: AppTypography.font(
                            fontWeight: FontWeight.w800,
                            fontSize: isCompact ? 17 : 21,
                            height: 1.15,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (devUnread > 0)
                          PositionedDirectional(
                            top: -6,
                            start: -5,
                            child: _UnreadCountBadge(
                              key: const ValueKey('devInboxTitleBadge'),
                              count: devUnread,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(width: isCompact ? 7 : 9),
            // زر «؟» بجانب اسم المنصة مباشرةً ليبقى بارزاً ومضيئاً وتتنفس أيقونات اليسار براحة
            HelpAppBarButton(
              anchorKey: _helpAnchor,
              compact: isCompact,
            ),
          ],
        ),
        const SizedBox(height: 2),
        AppHeaderDateWidget(compact: isCompact),
      ],
    );

    final actionWidgets = <Widget>[
      // زر الإعدادات (ترس بالنمط السابق الأنيق، ويضم الملف الشخصي وتبديل الوضع الفاتح/الداكن،
      // وتظهر فوقه نقطة حمراء مع الرقم عند وصول ردّ من المطوّر)
      ListenableBuilder(
        listenable: HelpState.instance,
        builder: (context, _) {
          final replyUnread = HelpState.instance.unreadReplyCount;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              IconButton(
                key: const ValueKey('headerSettingsButton'),
                style: compactActionStyle,
                constraints: isCompact
                    ? const BoxConstraints.tightFor(width: 36, height: 36)
                    : null,
                padding: isCompact ? EdgeInsets.zero : null,
                tooltip: replyUnread > 0
                    ? 'الإعدادات والحساب (لديك $replyUnread ردّ جديد من المطوّر)'
                    : 'الإعدادات والحساب',
                icon: Icon(
                  Icons.settings_rounded,
                  color: primaryColor,
                  size: isCompact ? 21 : 22,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
              if (replyUnread > 0)
                PositionedDirectional(
                  top: isCompact ? -1 : 3,
                  end: isCompact ? -1 : 3,
                  child: IgnorePointer(
                    child: _UnreadCountBadge(
                      key: const ValueKey('settingsUnreadReplyBadge'),
                      count: replyUnread,
                    ),
                  ),
                ),
            ],
          );
        },
      ),

      // زر ملء الشاشة (سطح المكتب الواسع فقط)
      if (!isCompact && !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) ...[
        const SizedBox(width: 4),
        IconButton(
          style: compactActionStyle,
          tooltip: _isFullscreen ? 'إنهاء ملء الشاشة (F11 / Esc)' : 'ملء الشاشة (F11)',
          icon: Icon(
            _isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            color: primaryColor,
          ),
          onPressed: _toggleFullscreen,
        ),
      ],

      SizedBox(width: isCompact ? 7 : 10),

      // زر التبرع بقلب أحمر نابض (بدل الملف الشخصي الذي نُقل إلى الإعدادات)
      ValueListenableBuilder<int>(
        valueListenable: DiscoverNavigation.currentPage,
        builder: (context, subPage, _) {
          final donationActive =
              _activeTabId == 'events' && subPage == DiscoverNavigation.donationsPage;
          return DonationHeaderButton(
            isActive: donationActive,
            compact: isCompact,
            onTap: _openDonations,
          );
        },
      ),
    ];

    return Scaffold(
      extendBody: isCompact,
      appBar: AppBar(
        toolbarHeight: isCompact ? 60 : 68,
        titleSpacing: isCompact ? 0 : 16,
        scrolledUnderElevation: 0,
        // على الهاتف نجمع العنوان (+ زر «؟») والتاريخ وأيقونات اليسار المريحة في صف واحد
        // بلا فراغ NavigationToolbar الزائد حتى يرتاح التاريخ والأيقونات معاً.
        title: isCompact
            ? Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 10),
                child: Row(
                  children: [
                    Expanded(child: titleBlock),
                    const SizedBox(width: 8),
                    ...actionWidgets,
                  ],
                ),
              )
            : titleBlock,
        actions: isCompact ? const [] : [...actionWidgets, const SizedBox(width: 14)],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NewsTickerBar(),
          Expanded(
            child: isCompact
                ? visibleTabs[currentIdx].widget
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildDesktopFloatingSidebar(
                        visibleTabs: visibleTabs,
                        primaryColor: primaryColor,
                        isDark: isDark,
                        screenWidth: screenWidth,
                      ),
                      Expanded(
                        child: ClipRect(
                          child: visibleTabs[currentIdx].widget,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: isCompact
          ? _buildMobileBottomBar(
              visibleTabs: visibleTabs,
              currentIdx: currentIdx,
              primaryColor: primaryColor,
              isDark: isDark,
            )
          : null,
    );
  }

  /// شريط التنقل الجانبي العائم الزجاجي المضيء للشاشات الكبيرة (ويندوز واللابتوب والتابلت).
  Widget _buildDesktopFloatingSidebar({
    required List<_ShellTab> visibleTabs,
    required Color primaryColor,
    required bool isDark,
    required double screenWidth,
  }) {
    final autoCompactRail = screenWidth < 820;
    final collapsed = autoCompactRail || _sidebarCollapsed;
    final sidebarWidth = collapsed ? 74.0 : (screenWidth >= 1200 ? 226.0 : 204.0);
    final dividerColor = primaryColor.withValues(alpha: isDark ? 0.22 : 0.14);

    return AnimatedContainer(
      key: const ValueKey('desktopFloatingGlassSidebar'),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: sidebarWidth + 18,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 14),
      child: Container(
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: MihrabGlass.glowingBorder(context),
            width: 1.2,
          ),
          boxShadow: MihrabGlass.glowShadows(context, floating: true),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showExpanded = !collapsed && constraints.maxWidth >= 140;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.symmetric(
                        horizontal: showExpanded ? 10 : 8,
                        vertical: 12,
                      ),
                      itemCount: visibleTabs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 5),
                      itemBuilder: (context, i) {
                        final tab = visibleTabs[i];
                        return _buildDesktopSidebarItem(
                          tab: tab,
                          isSelected: tab.id == _activeTabId,
                          collapsed: !showExpanded,
                          primaryColor: primaryColor,
                          isDark: isDark,
                        );
                      },
                    ),
                  ),
                  if (!autoCompactRail) ...[
                    Divider(height: 1, thickness: 0.9, color: dividerColor),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Tooltip(
                        message: _sidebarCollapsed
                            ? 'توسيع الشريط الجانبي'
                            : 'طي الشريط الجانبي',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const ValueKey('desktopSidebarToggleButton'),
                            onTap: () => setState(
                              () => _sidebarCollapsed = !_sidebarCollapsed,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              height: 36,
                              padding: EdgeInsets.symmetric(
                                horizontal: showExpanded ? 10 : 4,
                              ),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(
                                  alpha: isDark ? 0.10 : 0.06,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _sidebarCollapsed
                                        ? Icons.keyboard_double_arrow_left_rounded
                                        : Icons.keyboard_double_arrow_right_rounded,
                                    size: 18,
                                    color: primaryColor,
                                  ),
                                  if (showExpanded) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'طي القائمة',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white70
                                              : AppColors.lightTextSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebarItem({
    required _ShellTab tab,
    required bool isSelected,
    required bool collapsed,
    required Color primaryColor,
    required bool isDark,
  }) {
    final textColor = isSelected
        ? (isDark ? Colors.white : primaryColor)
        : (isDark
            ? Colors.white.withValues(alpha: 0.86)
            : AppColors.lightTextPrimary.withValues(alpha: 0.84));

    final tile = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTabSelected(tab.id),
        borderRadius: BorderRadius.circular(16),
        hoverColor: primaryColor.withValues(alpha: isDark ? 0.12 : 0.08),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : 12,
            vertical: collapsed ? 11 : 10,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: isDark ? 0.24 : 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? primaryColor.withValues(alpha: isDark ? 0.80 : 0.58)
                  : Colors.transparent,
              width: 1.15,
            ),
          ),
          child: collapsed
              ? Center(
                  child: Icon(
                    isSelected ? tab.activeIcon : tab.icon,
                    size: 21,
                    color: isSelected
                        ? primaryColor
                        : (isDark
                            ? Colors.white70
                            : AppColors.lightTextSecondary),
                  ),
                )
              : Row(
                  children: [
                    Icon(
                      isSelected ? tab.activeIcon : tab.icon,
                      size: 19,
                      color: isSelected
                          ? primaryColor
                          : (isDark
                              ? Colors.white70
                              : AppColors.lightTextSecondary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13.2,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    if (collapsed) {
      return Tooltip(message: tab.label, child: tile);
    }
    return tile;
  }

  /// شريط التنقل السفلي العائم الزجاجي المضيء (ثابت الحجم، زوايا ناعمة، المحتوى يتمرر عرضياً داخله).
  Widget _buildMobileBottomBar({
    required List<_ShellTab> visibleTabs,
    required int currentIdx,
    required Color primaryColor,
    required bool isDark,
  }) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: MihrabFrostedBar(
          key: const ValueKey('floatingGlassBottomNav'),
          height: 58,
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: SingleChildScrollView(
            controller: _mobileBottomNavScrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (final tab in visibleTabs)
                  Padding(
                    key: tab.id == _activeTabId ? _activeMobileTabKey : null,
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: _buildMobileBottomNavItem(
                      tab: tab,
                      isSelected: tab.id == _activeTabId,
                      primaryColor: primaryColor,
                      isDark: isDark,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBottomNavItem({
    required _ShellTab tab,
    required bool isSelected,
    required Color primaryColor,
    required bool isDark,
  }) {
    final textColor = isSelected
        ? (isDark ? Colors.white : primaryColor)
        : (isDark ? Colors.white.withValues(alpha: 0.90) : AppColors.lightTextPrimary.withValues(alpha: 0.85));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onTabSelected(tab.id),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minWidth: 66),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: isDark ? 0.28 : 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: isSelected
                ? Border.all(
                    color: primaryColor.withValues(alpha: isDark ? 0.85 : 0.65),
                    width: 1.2,
                  )
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isSelected ? tab.activeIcon : tab.icon,
                size: 20,
                color: isSelected
                    ? primaryColor
                    : (isDark ? Colors.white.withValues(alpha: 0.78) : AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                tab.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 10.5,
                  height: 1.15,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShellTab {
  final String id;
  final String label;
  final String shortLabel;
  final IconData icon;
  final IconData activeIcon;
  final Widget widget;

  const _ShellTab({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.activeIcon,
    required this.widget,
  });
}

/// شارة حمراء مضيئة تحمل عدد الرسائل غير المقروءة فوق «منصة محراب» أو أيقونة الإعدادات.
class _UnreadCountBadge extends StatelessWidget {
  final int count;

  const _UnreadCountBadge({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = count > 99 ? '99+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444),
        borderRadius: BorderRadius.circular(AppRadius.rPill),
        border: Border.all(
          color: isDark ? AppColors.darkSurface : Colors.white,
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEF4444).withValues(alpha: 0.55),
            blurRadius: 6,
          ),
        ],
      ),
      child: Text(
        label,
        style: AppTypography.font(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          height: 1.05,
        ),
      ),
    );
  }
}
