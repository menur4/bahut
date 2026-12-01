import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/grade_arrival_store.dart';
import '../../../grades/data/models/grade_model.dart';
import '../../../grades/presentation/providers/grades_provider.dart';

/// Dates d'arrivée des notes + dernière consultation de l'écran
class GradeArrivalState {
  final Map<int, DateTime> arrivals;
  final DateTime? lastViewed;

  const GradeArrivalState({this.arrivals = const {}, this.lastViewed});
}

final gradeArrivalProvider =
    StateNotifierProvider<GradeArrivalNotifier, GradeArrivalState>((ref) {
  return GradeArrivalNotifier(ref);
});

class GradeArrivalNotifier extends StateNotifier<GradeArrivalState> {
  GradeArrivalNotifier(Ref ref) : super(const GradeArrivalState()) {
    load();
    // fetchGrades() enregistre les arrivées avant de publier son état :
    // on recharge à chaque nouvelle synchronisation
    ref.listen<GradesState>(gradesStateProvider, (previous, next) {
      if (previous?.lastSync != next.lastSync) load();
    });
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // La tâche d'arrière-plan écrit depuis un autre isolate
    await prefs.reload();
    if (!mounted) return;
    state = GradeArrivalState(
      arrivals: GradeArrivalStore.readArrivals(prefs),
      lastViewed: GradeArrivalStore.readLastViewed(prefs),
    );
  }

  /// Marque toutes les notes comme consultées.
  /// Retourne la date de consultation précédente (pour garder les
  /// indicateurs « nouveau » visibles pendant la visite de l'écran).
  Future<DateTime?> markViewed() async {
    final previous = state.lastViewed;
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await GradeArrivalStore.writeLastViewed(prefs, now);
    if (mounted) {
      state = GradeArrivalState(arrivals: state.arrivals, lastViewed: now);
    }
    return previous;
  }
}

/// Une note du fil « Nouvelles notes »
class GradeFeedItem {
  final GradeModel grade;
  final String subjectName;

  /// Instant exact où l'app a détecté la note (null si arrivée avant
  /// l'installation de cette fonctionnalité)
  final DateTime? arrivedAt;

  const GradeFeedItem({
    required this.grade,
    required this.subjectName,
    this.arrivedAt,
  });

  /// Date utilisée pour le tri et le regroupement par jour :
  /// arrivée détectée, sinon date de saisie par le professeur, sinon date du devoir
  DateTime? get sortDate => arrivedAt ?? grade.dateSaisieTime ?? grade.dateTime;

  bool get hasExactArrival => arrivedAt != null;

  /// Arrivée après [cutoff] (null = jamais consulté → toute arrivée détectée)
  bool isUnreadSince(DateTime? cutoff) {
    if (arrivedAt == null) return false;
    return cutoff == null || arrivedAt!.isAfter(cutoff);
  }
}

/// Toutes les notes, de la plus récemment arrivée à la plus ancienne
final gradeFeedProvider = Provider<List<GradeFeedItem>>((ref) {
  final gradesState = ref.watch(gradesStateProvider);
  final arrivals = ref.watch(gradeArrivalProvider).arrivals;
  final subjectNames = gradesState.subjectNames;

  final items = gradesState.grades
      .map((g) => GradeFeedItem(
            grade: g,
            subjectName: subjectNames[g.codeMatiere] ?? g.libelleMatiere,
            arrivedAt: arrivals[g.id],
          ))
      .toList()
    ..sort((a, b) {
      final dateA = a.sortDate ?? DateTime(1900);
      final dateB = b.sortDate ?? DateTime(1900);
      final cmp = dateB.compareTo(dateA);
      if (cmp != 0) return cmp;
      // id plus élevé = note créée plus récemment côté École Directe
      return b.grade.id.compareTo(a.grade.id);
    });

  return items;
});

/// Nombre de notes arrivées depuis la dernière consultation de l'écran
final unreadGradesCountProvider = Provider<int>((ref) {
  final lastViewed = ref.watch(gradeArrivalProvider).lastViewed;
  return ref
      .watch(gradeFeedProvider)
      .where((item) => item.isUnreadSince(lastViewed))
      .length;
});
