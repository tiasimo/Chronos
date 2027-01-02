import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/theme.dart';
import 'screens/atlas_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/finances_screen.dart';
import 'screens/gym_screen.dart';
import 'screens/health_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/study_screen.dart';
import 'screens/work_screen.dart';
import 'services/chronos_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT');
  final store = ChronosStore();
  await store.initialize();
  runApp(ChronosApp(store: store));
}

class ChronosApp extends StatelessWidget {
  const ChronosApp({super.key, required this.store});
  final ChronosStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chronos',
      debugShowCheckedModeBanner: false,
      theme: ChronosTheme.dark(),
      home: AnimatedBuilder(
        animation: store,
        builder: (_, __) {
          if (!store.onboardingCompleted) {
            return OnboardingScreen(store: store);
          }
          return ChronosShell(store: store);
        },
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;
}

const List<_NavItem> _kAllNavItems = [
  _NavItem('home', 'Oggi', Icons.auto_awesome_rounded),
  _NavItem('calendar', 'Agenda', Icons.calendar_month_rounded),
  _NavItem('gym', 'Palestra', Icons.fitness_center_rounded),
  _NavItem('study', 'Studio', Icons.menu_book_rounded),
  _NavItem('work', 'Lavoro', Icons.assignment_ind_rounded),
  _NavItem('health', 'Salute', Icons.favorite_rounded),
  _NavItem('atlas', 'Atlas', Icons.explore_rounded),
  _NavItem('finances', 'Finanze', Icons.account_balance_wallet_rounded),
];

class ChronosShell extends StatefulWidget {
  const ChronosShell({super.key, required this.store});
  final ChronosStore store;

  @override
  State<ChronosShell> createState() => _ChronosShellState();
}

class _ChronosShellState extends State<ChronosShell> with WidgetsBindingObserver {
  String _section = 'home';
  bool _showingProfile = false;
  String? _calendarLaunchDateIso;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkWidgetDeepLink();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkWidgetDeepLink();
    }
  }

  Future<void> _checkWidgetDeepLink() async {
    final dateIso = await widget.store.nativeBridge.consumeLaunchDateIso();
    if (dateIso != null && dateIso.isNotEmpty && mounted) {
      setState(() {
        _calendarLaunchDateIso = dateIso;
        _section = 'calendar';
        _showingProfile = false;
      });
    }
  }

  List<_NavItem> get _visibleNav => _kAllNavItems
      .where((n) => n.id == 'home' || widget.store.modules[n.id] != false)
      .toList();

  void _navigate(String target) {
    setState(() {
      _showingProfile = false;
      _section = target;
    });
  }

  Widget _buildCurrentScreen() {
    final s = widget.store;
    if (_showingProfile) {
      return ProfileScreen(
        store: s,
        onClose: () => setState(() => _showingProfile = false),
      );
    }
    switch (_section) {
      case 'calendar':
        return CalendarScreen(store: s, initialDateIso: _calendarLaunchDateIso);
      case 'gym':
        return GymScreen(store: s);
      case 'study':
        return StudyScreen(store: s);
      case 'work':
        return WorkScreen(store: s);
      case 'health':
        return HealthScreen(store: s);
      case 'atlas':
        return AtlasScreen(store: s);
      case 'finances':
        return FinancesScreen(store: s);
      default:
        return HomeScreen(store: s, onNavigate: _navigate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isTablet = width >= 840;
    final nav = _visibleNav;
    if (!nav.any((n) => n.id == _section)) {
      _section = 'home';
    }

    return Scaffold(
      backgroundColor: ChronosColors.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isTablet) _buildTabletRail(nav),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Schermata corrente full-bleed con crossfade morbido
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  child: KeyedSubtree(
                    key: ValueKey(_showingProfile ? 'profile' : _section),
                    child: _buildCurrentScreen(),
                  ),
                ),

                // 2. Banner in-app Auto-Update (Positioned diretto figlio di Stack!)
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 8,
                  left: 16,
                  right: 74,
                  child: AnimatedBuilder(
                    animation: widget.store.updater,
                    builder: (_, __) {
                      final u = widget.store.updater;
                      final avail = u.availableUpdate;
                      if (avail == null || u.bannerDismissed) {
                        return const SizedBox.shrink();
                      }
                      return Material(
                        color: ChronosColors.surfaceHigh.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(16),
                        elevation: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ChronosColors.primary.withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.system_update_rounded, size: 18, color: ChronosColors.primaryLight),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  u.downloading
                                      ? u.statusMessage
                                      : 'Chronos v${avail.version} disponibile',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ChronosText.sans(12.5, weight: FontWeight.w600),
                                ),
                              ),
                              TextButton(
                                onPressed: u.downloading
                                    ? null
                                    : () => u.downloadAndInstall(avail),
                                child: const Text('Aggiorna'),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: u.dismissBanner,
                                icon: const Icon(Icons.close_rounded, size: 16),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // 3. Avatar Profilo fluttuante in alto a destra (sempre visibile!)
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 10,
                  right: 14,
                  child: Semantics(
                    button: true,
                    label: 'Apri profilo e impostazioni',
                    child: GestureDetector(
                      key: const Key('chronos_profile_avatar'),
                      onTap: () => setState(() => _showingProfile = !_showingProfile),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _showingProfile
                              ? ChronosColors.primary
                              : ChronosColors.surfaceHigh.withValues(alpha: 0.92),
                          border: Border.all(
                            color: _showingProfile
                                ? ChronosColors.gold
                                : ChronosColors.primaryLight.withValues(alpha: 0.55),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            widget.store.userName.trim().isEmpty
                                ? 'M'
                                : widget.store.userName.trim()[0].toUpperCase(),
                            style: ChronosText.serif(
                              17,
                              weight: FontWeight.w700,
                              color: _showingProfile
                                  ? ChronosColors.bgLowest
                                  : ChronosColors.text,
                            ),
                          ),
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
      bottomNavigationBar: isTablet ? null : _buildMobileDock(nav),
    );
  }

  Widget _buildTabletRail(List<_NavItem> nav) {
    return Container(
      width: 82,
      decoration: BoxDecoration(
        color: ChronosColors.bgLowest,
        border: Border(right: BorderSide(color: ChronosColors.ghostBorder(0.10))),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Text('CHRONOS', style: ChronosText.mono(10, color: ChronosColors.gold, letterSpacing: 1.1)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: nav.map((n) {
                  final active = !_showingProfile && _section == n.id;
                  final accent = ChronosColors.accentFor(n.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _navigate(n.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: active ? accent.withValues(alpha: 0.18) : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active ? accent.withValues(alpha: 0.45) : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(n.icon, size: 20, color: active ? accent : ChronosColors.textMuted),
                            const SizedBox(height: 4),
                            Text(
                              n.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ChronosText.sans(
                                10.5,
                                weight: active ? FontWeight.w700 : FontWeight.w500,
                                color: active ? ChronosColors.text : ChronosColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDock(List<_NavItem> nav) {
    return Container(
      decoration: BoxDecoration(
        color: ChronosColors.bgLowest.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: ChronosColors.ghostBorder(0.12))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            itemCount: nav.length,
            itemBuilder: (_, idx) {
              final n = nav[idx];
              final active = !_showingProfile && _section == n.id;
              final accent = ChronosColors.accentFor(n.id);
              return GestureDetector(
                onTap: () => _navigate(n.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? accent.withValues(alpha: 0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(n.icon, size: 19, color: active ? accent : ChronosColors.textMuted),
                      const SizedBox(height: 2),
                      Text(
                        n.label,
                        style: ChronosText.sans(
                          10.5,
                          weight: active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? ChronosColors.text : ChronosColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
