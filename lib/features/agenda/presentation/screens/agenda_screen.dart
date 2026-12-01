import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../homework/presentation/screens/homework_screen.dart';
import '../../../schedule/presentation/screens/schedule_screen.dart';

/// Agenda : emploi du temps (« Cours ») et cahier de texte (« Devoirs »)
/// réunis dans un même onglet.
///
/// `/schedule` ouvre l'onglet Cours, `/homework` l'onglet Devoirs (liens des
/// cartes de l'accueil, raccourcis et notifications).
class AgendaScreen extends ConsumerStatefulWidget {
  final int initialTab;

  const AgendaScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  late int _tab = widget.initialTab;

  @override
  void didUpdateWidget(covariant AgendaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);

    // Fond transparent : le dégradé est peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Text(
                'Agenda',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: PillSegmentedControl(
                labels: const ['Cours', 'Devoirs'],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
                palette: palette,
              ),
            ),
            Expanded(
              // Les deux vues restent montées : on garde le jour choisi et
              // la position de défilement en passant de l'une à l'autre
              child: IndexedStack(
                index: _tab,
                children: const [
                  ScheduleScreen(embedded: true),
                  HomeworkScreen(embedded: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
