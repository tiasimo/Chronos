import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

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
import 'widgets/glass_card.dart';
import 'widgets/living_backdrop.dart';
import 'widgets/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT');
  Intl.defaultLocale = 'it_IT';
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
      theme: buildChronosTheme(),
      home: AnimatedBuilder(
        animation: store,
        builder: (_, __) => store.onboardingCompleted
            ? ChronosShell(store: store)
            : OnboardingScreen(store: store),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.id, this.label, this.icon, this.accent);
  final String id;
  final String label;
  final IconData icon;
  final Color accent;
}

const _allNavItems = <_NavItem>[
  _NavItem('home', 'Oggi', Icons.auto_awesome_rounded, ChronosColors.accent),
  _NavItem('calendar', 'Agenda', Icons.calendar_month_rounded, ChronosColors.sky),
  _NavItem('gym', 'Palestra', Icons.fitness_center_rounded, ChronosColors.sky),
  _NavItem('study', 'Studio', Icons.menu_book_rounded, ChronosColors.star),
  _NavItem('atlas', 'Atlas', Icons.explore_rounded, ChronosColors.star),
  _NavItem('work', 'Lavoro', Icons.hub_rounded, ChronosColors.cyan),
  _NavItem('health', 'Salute', Icons.favorite_rounded, ChronosColors.emerald),
  _NavItem('finances', 'Finanze', Icons.account_balance_wallet_rounded, ChronosColors.star),
];

class ChronosShell extends StatefulWidget {
  const ChronosShell({super.key, required this.store});
  final ChronosStore store;

  @override
  State<ChronosShell> createState() => _ChronosShellState();
}

class _ChronosShellState extends State<ChronosShell> {
  String _activeSection = 'home';
  String _lastNonProfileSection = 'home';

  void _navigate(String id) {
    setState(() {
      if (id != 'profile') _lastNonProfileSection = id;
      _activeSection = id;
    });
  }

  Widget _buildScreen(ChronosStore store) {
    switch (_activeSection) {
      case 'calendar':
        return CalendarScreen(store: store);
      case 'gym':
        return GymScreen(store: store);
      case 'study':
        return StudyScreen(store: store);
      case 'atlas':
        return AtlasScreen(store: store);
      case 'work':
        return WorkScreen(store: store);
      case 'health':
        return HealthScreen(store: store);
      case 'finances':
        return FinancesScreen(store: store);
      case 'profile':
        return ProfileScreen(
          store: store,
          onClose: () => _navigate(_lastNonProfileSection),
        );
      default:
        return HomeScreen(store: store, onNavigate: _navigate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;
    final navItems = _allNavItems
        .where((item) => item.id == 'home' || store.modules[item.id] != false)
        .toList();

    if (_activeSection != 'profile' &&
        !navItems.any((i) => i.id == _activeSection)) {
      _activeSection = 'home';
    }

    final initials = store.userName.trim().isNotEmpty
        ? store.userName.trim()[0].toUpperCase()
        : 'C';

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: LivingBackdrop(section: _activeSection, store: store),
          ),
          SafeArea(
            bottom: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isTablet) _buildTabletRail(navItems),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          child: KeyedSubtree(
                            key: ValueKey(_activeSection),
                            child: _buildScreen(store),
                          ),
                        ),
                      ),
                      // Banner automatico quando esce una nuova versione di Chronos su GitHub
                      Positioned(
                        left: 14,
                        right: 66,
                        top: 10,
                        child: AnimatedBuilder(
                          animation: store.updater,
                          builder: (context, _) {
                            final upd = store.updater.availableUpdate;
                            if (upd == null || store.updater.bannerDismissed) {
                              return const SizedBox.shrink();
                            }
                            return ChronosGlass(
                              radius: 16,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              borderColor: ChronosColors.emerald.withValues(alpha: 0.65),
                              tintColor: const Color(0xFF0A1D22),
                              onTap: () => showUpdateDialog(context, store.updater, upd),
                              child: Row(
                                children: [
                                  const Icon(Icons.system_update_rounded, color: ChronosColors.emerald, size: 19),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Chronos v${upd.version} disponibile · Tocca per aggiornare',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: store.updater.dismissBanner,
                                    child: const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(Icons.close_rounded, size: 16, color: ChronosColors.textDim),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 14,
                        child: GestureDetector(
                          onTap: () => _navigate(
                            _activeSection == 'profile'
                                ? _lastNonProfileSection
                                : 'profile',
                          ),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: _activeSection == 'profile'
                                    ? [ChronosColors.champagne, const Color(0xFFB58A4A)]
                                    : [ChronosColors.surfaceHi, ChronosColors.surface],
                              ),
                              border: Border.all(
                                color: ChronosColors.champagne.withValues(alpha: 0.72),
                                width: 1.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  initials,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    color: _activeSection == 'profile'
                                        ? Colors.black
                                        : ChronosColors.champagne,
                                  ),
                                ),
                                Positioned(
                                  right: 2,
                                  bottom: 2,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: store.gistSync.isConnected
                                          ? ChronosColors.emerald
                                          : ChronosColors.star,
                                      border: Border.all(color: ChronosColors.bg, width: 1.5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!isTablet)
            Positioned(
              left: 12,
              right: 12,
              bottom: MediaQuery.paddingOf(context).bottom + 10,
              child: _buildPhoneDock(navItems),
            ),
        ],
      ),
    );
  }

  Widget _buildTabletRail(List<_NavItem> items) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: 92,
            decoration: BoxDecoration(
              color: ChronosColors.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: ChronosColors.stroke),
            ),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const Text(
                  'CHRONOS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                    color: ChronosColors.accent,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    children: items.map((item) {
                      final active = _activeSection == item.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _navigate(item.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: active
                                  ? item.accent.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              border: active
                                  ? Border.all(color: item.accent.withValues(alpha: 0.55))
                                  : null,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  item.icon,
                                  size: 21,
                                  color: active ? item.accent : ChronosColors.textDim,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                                    color: active ? Colors.white : ChronosColors.textDim,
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
        ),
      ),
    );
  }

  Widget _buildPhoneDock(List<_NavItem> items) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: ChronosColors.surface.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: ChronosColors.strokeHi),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: items.map((item) {
                final active = _activeSection == item.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _navigate(item.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: EdgeInsets.symmetric(
                      horizontal: active ? 13 : 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: active ? item.accent.withValues(alpha: 0.22) : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: active
                          ? Border.all(color: item.accent.withValues(alpha: 0.5))
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 20,
                          color: active ? item.accent : ChronosColors.textDim,
                        ),
                        if (active) ...[
                          const SizedBox(width: 6),
                          Text(
                            item.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
