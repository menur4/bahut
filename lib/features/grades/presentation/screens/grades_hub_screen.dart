import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/child_photo_provider.dart';
import '../../../averages/presentation/screens/averages_screen.dart';
import '../../../simulation/presentation/screens/simulation_screen.dart';
import '../../../statistics/presentation/screens/statistics_screen.dart';
import '../providers/grades_provider.dart';
import '../widgets/grades_list_content.dart';
import '../widgets/period_selector.dart';

/// Écran Notes : onglets Notes / Moyennes / Stats / Simulateur
class GradesHubScreen extends ConsumerStatefulWidget {
  const GradesHubScreen({super.key});

  @override
  ConsumerState<GradesHubScreen> createState() => _GradesHubScreenState();
}

class _GradesHubScreenState extends ConsumerState<GradesHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const _tabs = ['Notes', 'Moyennes', 'Stats', 'Simulateur'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(gradesStateProvider.notifier).fetchGrades();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final gradesState = ref.watch(gradesStateProvider);
    final selectedChild = ref.watch(authStateProvider).selectedChild;
    final photo = selectedChild == null
        ? null
        : ref.watch(childPhotoProvider(selectedChild)).valueOrNull;

    // Fond transparent : le dégradé est peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Titre + photo de l'élève
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Notes',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  _ChildAvatar(
                    photo: photo,
                    initial: (selectedChild?.prenom.isNotEmpty ?? false)
                        ? selectedChild!.prenom[0].toUpperCase()
                        : '?',
                    palette: palette,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Onglets en pilule
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) => PillSegmentedControl(
                  labels: _tabs,
                  selectedIndex: _tabController.index,
                  onChanged: (i) => _tabController.animateTo(i),
                  palette: palette,
                ),
              ),
            ),

            AnimatedBuilder(
              animation: _tabController,
              builder: (context, child) {
                // Trimestres pour Notes, Moyennes et Stats (pas le simulateur)
                if (_tabController.index > 2 || gradesState.periods.isEmpty) {
                  return const SizedBox(height: 8);
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 4),
                  child: PeriodSelector(
                    periods: gradesState.periods,
                    selectedPeriod: gradesState.selectedPeriod,
                    onPeriodChanged: (period) {
                      ref.read(gradesStateProvider.notifier).selectPeriod(period);
                    },
                    palette: palette,
                  ),
                );
              },
            ),

            // Contenu des onglets
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  GradesListContent(palette: palette),
                  const _AveragesTab(),
                  const _StatisticsTab(),
                  const _SimulatorTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photo ronde de l'élève (initiale en repli)
class _ChildAvatar extends StatelessWidget {
  final Uint8List? photo;
  final String initial;
  final AppColorPalette palette;

  const _ChildAvatar({
    required this.photo,
    required this.initial,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.primaryLight.withValues(alpha: 0.35),
        border: Border.all(color: palette.backgroundCard, width: 2.5),
        image: photo != null
            ? DecorationImage(
                image: MemoryImage(photo!),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              )
            : null,
      ),
      child: photo == null
          ? Text(
              initial,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.primaryDark,
              ),
            )
          : null,
    );
  }
}

/// Onglet Moyennes (version embarquée)
class _AveragesTab extends ConsumerWidget {
  const _AveragesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Réutilise le contenu de AveragesScreen sans son scaffold
    return const AveragesScreenContent();
  }
}

/// Onglet Statistiques (version embarquée)
class _StatisticsTab extends ConsumerWidget {
  const _StatisticsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const StatisticsScreenContent();
  }
}

/// Onglet Simulateur (version embarquée)
class _SimulatorTab extends ConsumerWidget {
  const _SimulatorTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const SimulationScreenContent();
  }
}
