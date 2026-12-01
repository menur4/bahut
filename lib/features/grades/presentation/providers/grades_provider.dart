import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/demo/demo_data.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/grade_arrival_store.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/seen_grades_store.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/grade_model.dart';

/// Informations sur une matière (nom, professeur, moyenne classe)
class SubjectInfo {
  final String name;
  final String? teacher;
  final double? classAverage;

  const SubjectInfo({
    required this.name,
    this.teacher,
    this.classAverage,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'teacher': teacher,
    'classAverage': classAverage,
  };

  SubjectInfo withClassAverage(double? value) =>
      SubjectInfo(name: name, teacher: teacher, classAverage: value);

  factory SubjectInfo.fromJson(Map<String, dynamic> json) => SubjectInfo(
    name: json['name'] as String,
    teacher: json['teacher'] as String?,
    classAverage: (json['classAverage'] as num?)?.toDouble(),
  );
}

/// État des notes
class GradesState {
  final bool isLoading;
  final List<GradeModel> grades;
  final List<PeriodModel> periods;
  final String? selectedPeriod;
  final String? errorMessage;
  final DateTime? lastSync;
  final Set<int> newGradeIds;

  /// Correspondance codeMatiere -> nom de discipline et professeur
  /// (sans moyenne de classe : voir [classAveragesByPeriod])
  final Map<String, SubjectInfo> baseSubjectInfos;

  /// Moyennes de classe officielles par période puis par matière
  /// (codePeriode -> codeMatiere -> moyenne /20). Vide si l'établissement ne
  /// les publie pas (parametrage.moyenneClasse = false) : l'API renvoie alors
  /// des valeurs sans signification, qu'il ne faut pas afficher.
  final Map<String, Map<String, double>> classAveragesByPeriod;

  const GradesState({
    this.isLoading = false,
    this.grades = const [],
    this.periods = const [],
    this.selectedPeriod,
    this.errorMessage,
    this.lastSync,
    this.newGradeIds = const {},
    Map<String, SubjectInfo> subjectInfos = const {},
    this.classAveragesByPeriod = const {},
  }) : baseSubjectInfos = subjectInfos;

  /// Infos de matières avec la moyenne de classe de la période sélectionnée
  Map<String, SubjectInfo> get subjectInfos {
    final classAvgs = classAveragesByPeriod[selectedPeriod] ?? const {};
    return baseSubjectInfos.map(
      (code, info) => MapEntry(code, info.withClassAverage(classAvgs[code])),
    );
  }

  /// Getter pour compatibilité - retourne juste les noms
  Map<String, String> get subjectNames =>
      subjectInfos.map((k, v) => MapEntry(k, v.name));

  /// Vérifie si une note est nouvelle
  bool isNewGrade(int gradeId) => newGradeIds.contains(gradeId);

  /// Nom de la période sélectionnée (ex: "Trimestre 1" au lieu de "A001")
  String? get selectedPeriodName {
    if (selectedPeriod == null) return null;
    final period = periods.where((p) => p.codePeriode == selectedPeriod).firstOrNull;
    return period?.periode;
  }

  /// Notes filtrées par période
  List<GradeModel> get filteredGrades {
    if (selectedPeriod == null) return grades;
    return grades.where((g) => g.codePeriode == selectedPeriod).toList();
  }

  /// Notes groupées par matière principale (codeMatiere)
  /// La clé est le codeMatiere, la valeur contient toutes les notes
  /// (y compris celles des sous-matières)
  Map<String, List<GradeModel>> get gradesBySubjectCode {
    final filtered = filteredGrades;
    final mapByCode = <String, List<GradeModel>>{};
    for (final grade in filtered) {
      mapByCode.putIfAbsent(grade.codeMatiere, () => []).add(grade);
    }
    return mapByCode;
  }

  /// Notes groupées par matière principale (codeMatiere)
  /// La clé est le nom de la matière principale, la valeur contient toutes les notes
  /// (y compris celles des sous-matières)
  Map<String, List<GradeModel>> get gradesBySubject {
    final mapByCode = gradesBySubjectCode;

    // Convertir en map avec le nom de la matière principale comme clé
    final map = <String, List<GradeModel>>{};
    for (final entry in mapByCode.entries) {
      final codeMatiere = entry.key;
      final grades = entry.value;
      // Utiliser le nom de discipline depuis subjectInfos (API) ou fallback sur mainSubjectName
      final subjectName = subjectInfos[codeMatiere]?.name ?? grades.first.mainSubjectName;
      map[subjectName] = grades;
    }

    // Trier par nom de matière
    final sorted = Map.fromEntries(
      map.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    return sorted;
  }

  /// Récupère les infos d'une matière par son code
  SubjectInfo? getSubjectInfo(String codeMatiere) => subjectInfos[codeMatiere];

  /// Calcule la moyenne générale pour la période sélectionnée
  double? get generalAverage {
    final gradesBySub = gradesBySubject;
    if (gradesBySub.isEmpty) return null;

    double sumAverages = 0;
    int countSubjects = 0;

    for (final entry in gradesBySub.entries) {
      final grades = entry.value;
      double sumWeighted = 0;
      double sumCoef = 0;

      for (final grade in grades) {
        final val = grade.valeurSur20;
        if (val != null && grade.isValidForCalculation) {
          sumWeighted += val * grade.coefDouble;
          sumCoef += grade.coefDouble;
        }
      }

      if (sumCoef > 0) {
        sumAverages += sumWeighted / sumCoef;
        countSubjects++;
      }
    }

    if (countSubjects == 0) return null;
    return sumAverages / countSubjects;
  }

  /// Calcule la moyenne générale de la classe pour la période sélectionnée
  double? get classGeneralAverage {
    final mapByCode = gradesBySubjectCode;
    if (mapByCode.isEmpty) return null;

    double sumAverages = 0;
    int countSubjects = 0;

    for (final codeMatiere in mapByCode.keys) {
      final info = subjectInfos[codeMatiere];
      if (info?.classAverage != null) {
        sumAverages += info!.classAverage!;
        countSubjects++;
      }
    }

    if (countSubjects == 0) return null;
    return sumAverages / countSubjects;
  }

  GradesState copyWith({
    bool? isLoading,
    List<GradeModel>? grades,
    List<PeriodModel>? periods,
    String? selectedPeriod,
    String? errorMessage,
    DateTime? lastSync,
    Set<int>? newGradeIds,
    Map<String, SubjectInfo>? subjectInfos,
    Map<String, Map<String, double>>? classAveragesByPeriod,
  }) {
    return GradesState(
      isLoading: isLoading ?? this.isLoading,
      grades: grades ?? this.grades,
      periods: periods ?? this.periods,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      errorMessage: errorMessage,
      lastSync: lastSync ?? this.lastSync,
      newGradeIds: newGradeIds ?? this.newGradeIds,
      subjectInfos: subjectInfos ?? baseSubjectInfos,
      classAveragesByPeriod:
          classAveragesByPeriod ?? this.classAveragesByPeriod,
    );
  }
}

/// Provider pour les notes
final gradesStateProvider = StateNotifierProvider<GradesNotifier, GradesState>((ref) {
  return GradesNotifier(ref);
});

/// Notifier pour gérer les notes
class GradesNotifier extends StateNotifier<GradesState> {
  final Ref _ref;

  GradesNotifier(this._ref) : super(const GradesState()) {
    _loadCachedGrades();
  }

  /// Charger les notes depuis le cache
  Future<void> _loadCachedGrades() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString(AppConstants.prefGradesCache);
      final lastSyncStr = prefs.getString(AppConstants.prefLastSync);

      if (cacheJson != null) {
        final Map<String, dynamic> cache = jsonDecode(cacheJson);
        final gradesList = (cache['grades'] as List?)
            ?.map((e) => GradeModel.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];
        final periodsList = (cache['periods'] as List?)
            ?.map((e) => PeriodModel.fromJson(e as Map<String, dynamic>))
            .toList() ?? [];

        // Charger subjectInfos (nouveau format) ou subjectNames (ancien format)
        Map<String, SubjectInfo> subjectInfosMap = {};
        if (cache['subjectInfos'] != null) {
          // Moyenne de classe ignorée : les anciens caches contenaient des
          // valeurs non publiées (voir classAveragesByPeriod)
          subjectInfosMap = (cache['subjectInfos'] as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, SubjectInfo.fromJson(v as Map<String, dynamic>).withClassAverage(null)));
        } else if (cache['subjectNames'] != null) {
          // Migration depuis l'ancien format
          subjectInfosMap = (cache['subjectNames'] as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, SubjectInfo(name: v as String)));
        }

        DateTime? lastSync;
        if (lastSyncStr != null) {
          lastSync = DateTime.tryParse(lastSyncStr);
        }

        // Sélectionner la période en cours
        final currentPeriod = _findCurrentPeriod(periodsList);

        state = state.copyWith(
          grades: gradesList,
          periods: periodsList,
          selectedPeriod: currentPeriod?.codePeriode ?? (periodsList.isNotEmpty ? periodsList.first.codePeriode : null),
          lastSync: lastSync,
          subjectInfos: subjectInfosMap,
          classAveragesByPeriod: _decodeClassAverages(cache['classAveragesByPeriod']),
        );
      }
    } catch (e) {
      // Ignorer les erreurs de cache
    }
  }

  /// Récupérer les notes depuis l'API
  Future<void> fetchGrades({bool forceRefresh = false}) async {
    final authState = _ref.read(authStateProvider);
    final selectedChild = authState.selectedChild;

    if (selectedChild == null) {
      state = state.copyWith(errorMessage: 'Aucun élève sélectionné');
      return;
    }

    // Mode démonstration : utiliser les données fictives
    if (authState.isDemoMode) {
      await _loadDemoGrades();
      return;
    }

    // Vérifier si le cache est valide
    if (!forceRefresh && state.lastSync != null) {
      final cacheAge = DateTime.now().difference(state.lastSync!);
      if (cacheAge.inHours < AppConstants.cacheValidityHours && state.grades.isNotEmpty) {
        return;
      }
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final apiClient = _ref.read(apiClientProvider);
      final response = await apiClient.post(
        ApiConstants.gradesEndpoint(selectedChild.id),
        queryParameters: {'verbe': 'get'},
      );

      // Parser les notes
      final data = response['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const ServerException(message: 'Réponse invalide');
      }

      // Extraire les notes
      final notesList = data['notes'] as List? ?? [];
      debugPrint('[GRADES] Nombre total de notes reçues: ${notesList.length}');

      // Debug: lister toutes les matières uniques avec leurs détails
      final matieresParCode = <String, Set<String>>{};
      for (final note in notesList) {
        final noteMap = note as Map<String, dynamic>;
        final codeMatiere = noteMap['codeMatiere'] as String? ?? 'UNKNOWN';
        final libelleMatiere = noteMap['libelleMatiere'] as String? ?? '';
        final codeSousMatiere = noteMap['codeSousMatiere'] as String?;
        final sousMatiere = codeSousMatiere != null && codeSousMatiere.isNotEmpty
            ? ' (sous: $codeSousMatiere)'
            : '';
        matieresParCode.putIfAbsent(codeMatiere, () => {}).add('$libelleMatiere$sousMatiere');
      }
      debugPrint('[GRADES] Matières par code:');
      for (final entry in matieresParCode.entries) {
        debugPrint('  ${entry.key}: ${entry.value}');
      }
      debugPrint('[GRADES] Nombre de matières uniques (par codeMatiere): ${matieresParCode.length}');

      final grades = notesList
          .map((e) => GradeModel.fromJson(e as Map<String, dynamic>))
          .toList();

      // Extraire les périodes
      final periodesList = data['periodes'] as List? ?? [];

      // Extraire la correspondance codeMatiere -> discipline depuis les périodes
      // On ne garde que les disciplines avec coef > 0 (matières principales, pas les sous-matières)
      final subjectInfos = <String, SubjectInfo>{};
      if (periodesList.isNotEmpty) {
        final firstPeriod = periodesList.first as Map<String, dynamic>;
        if (firstPeriod.containsKey('ensembleMatieres')) {
          final ensembleMatieres = firstPeriod['ensembleMatieres'] as Map<String, dynamic>?;
          if (ensembleMatieres != null && ensembleMatieres.containsKey('disciplines')) {
            final disciplines = ensembleMatieres['disciplines'] as List?;
            if (disciplines != null) {
              debugPrint('[GRADES] Disciplines trouvées dans périodes:');
              for (final disc in disciplines) {
                final d = disc as Map<String, dynamic>;
                final codeMatiere = d['codeMatiere'] as String?;
                final disciplineName = d['discipline'] as String?;
                final coef = d['coef'];
                final professeurs = d['professeurs'] as List?;
                final moyenneClasse = d['moyenneClasse'] as String?;

                // Extraire le premier professeur s'il y en a
                String? teacher;
                if (professeurs != null && professeurs.isNotEmpty) {
                  final firstProf = professeurs.first;
                  if (firstProf is Map<String, dynamic>) {
                    teacher = firstProf['nom'] as String?;
                  } else if (firstProf is String) {
                    teacher = firstProf;
                  }
                }

                // Moyenne de classe : lue par période plus bas (classAveragesByPeriod)
                final classAvg = _parseAverage(moyenneClasse);

                debugPrint('  $codeMatiere: $disciplineName (coef: $coef, prof: $teacher, moy: $classAvg)');

                // Ne garder que les matières principales (coef > 0)
                if (codeMatiere != null && disciplineName != null) {
                  final coefValue = coef is num ? coef.toDouble() : double.tryParse(coef?.toString() ?? '0') ?? 0;
                  if (coefValue > 0 && !subjectInfos.containsKey(codeMatiere)) {
                    subjectInfos[codeMatiere] = SubjectInfo(
                      name: disciplineName,
                      teacher: teacher,
                    );
                  }
                }
              }
              debugPrint('[GRADES] Correspondance subjectInfos: $subjectInfos');
            }
          }
        }
      }

      // Moyennes de classe officielles, par période — uniquement si
      // l'établissement les publie
      final parametrage = data['parametrage'] as Map<String, dynamic>?;
      final classAveragesPublished = parametrage?['moyenneClasse'] == true;
      final classAveragesByPeriod = classAveragesPublished
          ? _classAveragesByPeriod(periodesList)
          : <String, Map<String, double>>{};
      debugPrint('[GRADES] Moyennes de classe publiées: $classAveragesPublished');

      final periods = periodesList
          .map((e) => PeriodModel.fromJson(e as Map<String, dynamic>))
          .where((p) => !p.annuel) // Exclure la période annuelle
          .toList();

      // Identifier les nouvelles notes
      final prefs = await SharedPreferences.getInstance();
      // La tâche d'arrière-plan met à jour les IDs vus depuis un autre isolate :
      // sans reload, le cache mémoire est périmé et la note serait re-notifiée
      await prefs.reload();
      final currentIds = grades.map((g) => g.id).toSet();
      // Notes déjà vues POUR CET ÉLÈVE (null = première synchronisation)
      final seenIds =
          await SeenGradesStore.read(prefs, selectedChild.id, currentIds);

      // Première synchronisation de cet élève : rien n'est « nouveau »
      // (sinon toutes ses notes seraient notifiées d'un coup)
      final newIds =
          seenIds == null ? <int>{} : currentIds.difference(seenIds);

      // Mémoriser l'instant d'arrivée des nouvelles notes
      await GradeArrivalStore.recordArrivals(prefs, newIds);

      // Sauvegarder tous les IDs comme vus
      await SeenGradesStore.write(prefs, selectedChild.id, currentIds);

      // Envoyer une notification si de nouvelles notes
      if (newIds.isNotEmpty) {
        final notificationService = _ref.read(notificationServiceProvider);
        // Trouver le nom de la matière de la première nouvelle note
        final newGrade = grades.firstWhere((g) => newIds.contains(g.id));
        await notificationService.showNewGradesNotification(
          count: newIds.length,
          subjectName: newGrade.mainSubjectName,
        );
      }

      // Sauvegarder dans le cache
      await _saveToCache(grades, periods, subjectInfos, classAveragesByPeriod);

      // Sélectionner la période en cours (basée sur la date actuelle)
      final currentPeriod = _findCurrentPeriod(periods);

      state = state.copyWith(
        isLoading: false,
        grades: grades,
        periods: periods,
        selectedPeriod: currentPeriod?.codePeriode ?? (periods.isNotEmpty ? periods.first.codePeriode : null),
        lastSync: DateTime.now(),
        newGradeIds: newIds,
        subjectInfos: subjectInfos,
        classAveragesByPeriod: classAveragesByPeriod,
      );
    } on AuthException catch (e) {
      if (e.isTokenExpired) {
        // Tenter de rafraîchir le token
        final refreshed = await _ref.read(authStateProvider.notifier).refreshToken();
        if (refreshed) {
          return fetchGrades(forceRefresh: true);
        }
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } on NetworkException catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Pas de connexion internet',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Erreur lors de la récupération des notes',
      );
    }
  }

  /// Charger les notes de démonstration
  Future<void> _loadDemoGrades() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    // Simuler un léger délai réseau pour plus de réalisme
    await Future.delayed(const Duration(milliseconds: 500));

    final grades = DemoData.demoGrades;
    final periods = DemoData.demoPeriods;

    // Convertir les infos de matières démo en SubjectInfo
    final subjectInfos = DemoData.demoSubjectInfos.map(
      (code, info) => MapEntry(
        code,
        SubjectInfo(
          name: info['name'] as String,
          teacher: info['teacher'] as String?,
        ),
      ),
    );
    final demoClassAverages = <String, double>{
      for (final e in DemoData.demoSubjectInfos.entries)
        if (e.value['classAverage'] != null)
          e.key: (e.value['classAverage'] as num).toDouble(),
    };

    // Sélectionner la période en cours
    final currentPeriod = _findCurrentPeriod(periods);

    state = state.copyWith(
      isLoading: false,
      grades: grades,
      periods: periods,
      selectedPeriod: currentPeriod?.codePeriode ?? periods.first.codePeriode,
      lastSync: DateTime.now(),
      newGradeIds: const {},
      subjectInfos: subjectInfos,
      classAveragesByPeriod: {
        for (final p in periods) p.codePeriode: demoClassAverages,
      },
    );
  }

  /// Sauvegarder les notes dans le cache
  Future<void> _saveToCache(
    List<GradeModel> grades,
    List<PeriodModel> periods,
    Map<String, SubjectInfo> subjectInfos,
    Map<String, Map<String, double>> classAveragesByPeriod,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cache = {
        'grades': grades.map((e) => e.toJson()).toList(),
        'periods': periods.map((e) => e.toJson()).toList(),
        'subjectInfos': subjectInfos.map((k, v) => MapEntry(k, v.toJson())),
        'classAveragesByPeriod': classAveragesByPeriod,
      };
      await prefs.setString(AppConstants.prefGradesCache, jsonEncode(cache));
      await prefs.setString(AppConstants.prefLastSync, DateTime.now().toIso8601String());
    } catch (e) {
      // Ignorer les erreurs de sauvegarde
    }
  }

  /// Sélectionner une période
  void selectPeriod(String? period) {
    state = state.copyWith(selectedPeriod: period);
  }

  /// Trouve la période en cours basée sur la date actuelle
  PeriodModel? _findCurrentPeriod(List<PeriodModel> periods) {
    if (periods.isEmpty) return null;

    final now = DateTime.now();

    for (final period in periods) {
      if (period.dateDebut != null && period.dateFin != null) {
        try {
          final debut = DateTime.parse(period.dateDebut!);
          final fin = DateTime.parse(period.dateFin!);

          if (now.isAfter(debut) && now.isBefore(fin.add(const Duration(days: 1)))) {
            return period;
          }
        } catch (_) {
          // Ignorer les erreurs de parsing de date
        }
      }
    }

    // Si aucune période ne correspond, retourner la dernière non clôturée
    // ou la dernière période
    for (final period in periods.reversed) {
      if (!period.cloture) {
        return period;
      }
    }

    return periods.isNotEmpty ? periods.last : null;
  }

  /// Vider le cache
  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.prefGradesCache);
    await prefs.remove(AppConstants.prefLastSync);
    state = const GradesState();
  }
}

/// « 14,52 » → 14.52 ; vide ou invalide → null
double? _parseAverage(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return double.tryParse(text.replaceAll(',', '.'));
}

/// Moyennes de classe officielles par période et par matière principale
/// (coef > 0), depuis periodes[].ensembleMatieres.disciplines[].moyenneClasse
Map<String, Map<String, double>> _classAveragesByPeriod(List periodesList) {
  final result = <String, Map<String, double>>{};
  for (final p in periodesList) {
    if (p is! Map<String, dynamic>) continue;
    final code = p['codePeriode'] as String?;
    final em = p['ensembleMatieres'] as Map<String, dynamic>?;
    final disciplines = em?['disciplines'] as List?;
    if (code == null || disciplines == null) continue;
    final perSubject = <String, double>{};
    for (final d in disciplines) {
      if (d is! Map<String, dynamic>) continue;
      if (d['sousMatiere'] == true) continue;
      final subject = d['codeMatiere'] as String?;
      final avg = _parseAverage(d['moyenneClasse']);
      if (subject != null && avg != null) {
        perSubject.putIfAbsent(subject, () => avg);
      }
    }
    if (perSubject.isNotEmpty) result[code] = perSubject;
  }
  return result;
}

Map<String, Map<String, double>> _decodeClassAverages(Object? json) {
  if (json is! Map) return const {};
  try {
    return json.map((period, subjects) => MapEntry(
          period as String,
          (subjects as Map).map(
            (code, value) => MapEntry(code as String, (value as num).toDouble()),
          ),
        ));
  } catch (_) {
    return const {};
  }
}
