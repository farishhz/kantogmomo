import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_dock.dart';
import 'core/backup_action.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'screens/about_screen.dart';
import 'screens/ai_chat_screen.dart';
import 'screens/audit_log_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/control_hub_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/docker_screen.dart';
import 'screens/doctor_screen.dart';
import 'screens/file_browser_screen.dart';
import 'screens/logs_screen.dart';
import 'screens/monitoring_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/ops_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/processes_screen.dart';
import 'screens/security_screen.dart';
import 'screens/servers_screen.dart';
import 'screens/settings/diagnostics_screen.dart';
import 'screens/settings/notifications_settings_screen.dart';
import 'screens/settings/pin_settings_screen.dart';
import 'screens/settings/widget_settings_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/ssl_monitor_screen.dart';
import 'screens/terminal_screen.dart';
import 'screens/transfers_screen.dart';
import 'services/audit_service.dart';
import 'services/notification_service.dart';
import 'services/pin_service.dart';
import 'state/app_state.dart';
import 'widgets/kinetic_splash.dart';
import 'widgets/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  } catch (_) {}

  /// Kalau ada error build, tampilkan di layar supaya tidak cuma putih.
  ErrorWidget.builder = (details) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Palette.creamSoft,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: SelectableText(
              'Aplikasi error:\n\n${details.exception}\n\n${details.stack ?? ''}',
              style: const TextStyle(
                color: Palette.crimson,
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  };

  runApp(const KantongMomoApp());
}

class KantongMomoApp extends StatelessWidget {
  const KantongMomoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..bootstrap(),
      child: const AppView(),
    );
  }
}

typedef _AppThemeConfig = ({
  bool dark,
  String themeId,
  bool dynamicColor,
  int? accentColor,
  String language,
});

/// MaterialApp hanya di-rebuild saat konfigurasi tema atau bahasa berubah,
/// bukan setiap kali metrik server/status layanan diperbarui.
class AppView extends StatelessWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector<AppState, _AppThemeConfig>(
      selector: (_, state) => (
        dark: state.dark,
        themeId: state.themeId,
        dynamicColor: state.dynamicColor,
        accentColor: state.accentColor,
        language: state.language,
      ),
      builder: (context, cfg, _) {
        final preset = AppThemes.byId(cfg.themeId);
        final seedColor = cfg.dynamicColor && cfg.accentColor != null
            ? Color(cfg.accentColor!)
            : null;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            statusBarIconBrightness:
                cfg.dark ? Brightness.light : Brightness.dark,
            systemNavigationBarIconBrightness:
                cfg.dark ? Brightness.light : Brightness.dark,
          ),
          child: MaterialApp(
            title: 'Kantong Momo',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(
              Brightness.light,
              seedColor: seedColor,
              preset: preset,
            ),
            darkTheme: buildTheme(
              Brightness.dark,
              seedColor: seedColor,
              preset: preset,
            ),
            themeMode: cfg.dark ? ThemeMode.dark : ThemeMode.light,
            locale: L10n.locale,
            supportedLocales: L10n.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            initialRoute: '/',
            routes: {
              '/': (_) => const SplashScreen(),
              '/connect': (_) => const ConnectScreen(),
              '/home': (_) => const MainShell(),
              '/kontrol': (_) => const MainShell(initialIndex: 1),
              '/proxmox': (_) => const MainShell(initialIndex: 1, controlSubTab: 3),
              '/files': (_) => const MainShell(initialIndex: 2),
              '/ai': (_) => const MainShell(initialIndex: 3),
              '/services': (_) => const MainShell(initialIndex: 1),
              '/terminal': (_) => const TerminalScreen(),
              '/ops': (_) => const OpsScreen(),
              '/ops/logs': (_) => const LogsScreen(),
              '/ops/docker': (_) => const DockerScreen(),
              '/ops/processes': (_) => const ProcessesScreen(),
              '/ops/doctor': (_) => const DoctorScreen(),
              '/ops/ssl': (_) => const SslMonitorScreen(),
              '/ops/security': (_) => const SecurityScreen(),
              '/audit': (_) => const AuditLogScreen(),
              '/transfers': (_) => const TransfersScreen(),
              '/settings/monitoring': (_) => const MonitoringScreen(),
              '/servers': (_) => const ServersScreen(),
              '/notifications': (_) => const NotificationsScreen(),
              '/about': (_) => const AboutScreen(),
              '/settings': (_) => const SettingsScreen(),
              '/settings/notifications': (_) =>
                  const NotificationsSettingsScreen(),
              '/settings/widget': (_) => const WidgetSettingsScreen(),
              '/settings/pin': (_) => const PinSettingsScreen(),
              '/settings/diagnostics': (_) => const DiagnosticsScreen(),
              '/pin': (_) => const PinLockScreen(),
            },
          ),
        );
      },
    );
  }
}

/// Splash Screen kinetik 60 FPS bergaya Oto Motion / TransGood:
/// - Logo vektor bare 'KM' + wordmark "Kantong Momo" trim-path draw-on (tanpa gambar statis).
/// - Dijamin anti-stuck: listener AppState + failsafe timeout 2.4 detik + try/catch PIN.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _animDurationMs = 950;
  static const _warmupDelayMs = 150;
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _animDurationMs),
  );
  late final AppState _state;
  bool _navigated = false;
  bool _animDone = false;
  Timer? _warmupTimer;
  Timer? _failsafeTimer;

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    _state.addListener(_tryProceed);
    _anim.addStatusListener(_onAnimStatus);

    // Tunggu frame pertama Android selesai + warmup 150ms agar animasi 60 FPS utuh tanpa skip.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _navigated) return;
      _warmupTimer = Timer(const Duration(milliseconds: _warmupDelayMs), () {
        if (!mounted || _navigated) return;
        _anim.forward();
      });
    });

    // Failsafe keras: tidak mungkin macet di splash lebih dari 2.2 detik.
    _failsafeTimer = Timer(const Duration(milliseconds: 2200), () {
      _navigateNow();
    });
  }

  void _onAnimStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _animDone = true;
      _tryProceed();
    }
  }

  @override
  void dispose() {
    _state.removeListener(_tryProceed);
    _anim.removeStatusListener(_onAnimStatus);
    _warmupTimer?.cancel();
    _failsafeTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _tryProceed() {
    if (_navigated || !mounted) return;
    if (_animDone && _state.ready) {
      _navigateNow();
    }
  }

  Future<void> _navigateNow() async {
    if (_navigated || !mounted) return;
    _navigated = true;
    _warmupTimer?.cancel();
    _failsafeTimer?.cancel();
    _state.removeListener(_tryProceed);

    var locked = false;
    try {
      locked = await PinService.instance
          .hasPin()
          .timeout(const Duration(seconds: 1));
    } catch (_) {
      locked = false;
    }

    if (!mounted) return;
    final target = locked
        ? '/pin'
        : (_state.isConnected ? (_state.pendingRoute ?? '/home') : '/connect');
    _state.pendingRoute = null;
    Navigator.of(context).pushReplacementNamed(target);
    unawaited(NotificationService.requestPermission());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF111216) : Colors.white,
      body: KineticSplashView(
        animation: _anim,
        durationMs: _animDurationMs.toDouble(),
        isDark: isDark,
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialIndex = 0,
    this.controlSubTab = 0,
  });

  final int initialIndex;
  final int controlSubTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index;
  late final Set<int> _mountedTabs;
  final List<Widget?> _pages = List<Widget?>.filled(5, null);

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 4);
    _mountedTabs = {_index};
    _ensureTab(_index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkAutoUpdateSilently(context);
    });
  }

  Widget _buildTab(int index) => switch (index) {
        0 => const DashboardScreen(),
        1 => ControlHubScreen(initialSubTab: widget.controlSubTab),
        2 => const FileBrowserScreen(),
        3 => const AiChatScreen(),
        _ => const TerminalScreen(),
      };

  void _ensureTab(int index) {
    _mountedTabs.add(index);
    _pages[index] ??= _buildTab(index);
  }

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _ensureTab(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    context.select<AppState, String>((s) => s.language);
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
        body: SafeArea(
          top: true,
          bottom: false,
          child: IndexedStack(
            index: _index,
            children: List<Widget>.generate(
              5,
              (i) => _mountedTabs.contains(i)
                  ? _pages[i]!
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        bottomNavigationBar: keyboardVisible
            ? null
            : AppDock(
                index: _index,
                onDestination: _selectTab,
                onAction: _handleAction,
                onSettings: () => Navigator.of(context).pushNamed('/settings'),
              ),
      ),
    );
  }

  DateTime? _lastBackAt;

  void _handleSystemBack() {
    final now = DateTime.now();
    final last = _lastBackAt;
    _lastBackAt = now;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(L10n.t('app.exitHint')),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleAction(DockAction action) async {
    final state = context.read<AppState>();
    switch (action) {
      case DockAction.terminal:
        await Navigator.of(context).pushNamed('/terminal');
        return;
      case DockAction.tools:
        await Navigator.of(context).pushNamed('/ops');
        return;
      case DockAction.backup:
        await runBackupDialog(context);
        return;
      case DockAction.restart:
        final ok = await _confirm(
          L10n.t('dash.restartTitle'),
          L10n.t('dash.restartBody'),
          destructive: true,
        );
        if (ok != true || !mounted) return;
        try {
          await state.ssh.run('reboot');
        } catch (_) {
          // Server memutus koneksi lebih cepat sebelum perintah selesai.
        }
        AuditService.instance.log(
          'Reboot server',
          'Perintah reboot dikirim ke server.',
          server: state.serverKey,
          risk: 'danger',
        );
        if (!mounted) return;
        state.disconnect();
        Navigator.of(context).pushReplacementNamed('/connect');
        return;
    }
  }

  Future<bool?> _confirm(String title, String body,
      {bool destructive = false}) async {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Palette.crimson,
                    foregroundColor: Colors.white,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(destructive
                ? L10n.t('dash.restartConfirm')
                : L10n.t('common.run')),
          ),
        ],
      ),
    );
  }
}
