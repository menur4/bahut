import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_service.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/homework_reminder_planner.dart';
import 'homework_provider.dart';

/// Réglages des rappels
class HomeworkRemindersState {
  final bool homeworkEnabled;
  final bool testsEnabled;

  /// Nombre de rappels actuellement programmés (affiché dans les réglages)
  final int scheduledCount;

  const HomeworkRemindersState({
    this.homeworkEnabled = false,
    this.testsEnabled = false,
    this.scheduledCount = 0,
  });

  HomeworkRemindersState copyWith({
    bool? homeworkEnabled,
    bool? testsEnabled,
    int? scheduledCount,
  }) {
    return HomeworkRemindersState(
      homeworkEnabled: homeworkEnabled ?? this.homeworkEnabled,
      testsEnabled: testsEnabled ?? this.testsEnabled,
      scheduledCount: scheduledCount ?? this.scheduledCount,
    );
  }
}

/// Programme les rappels de devoirs et de contrôles.
///
/// Les rappels sont recalculés à chaque chargement des devoirs : un devoir
/// ajouté, déplacé ou effectué met donc ses rappels à jour.
final homeworkRemindersProvider =
    StateNotifierProvider<HomeworkRemindersNotifier, HomeworkRemindersState>(
        (ref) {
  return HomeworkRemindersNotifier(ref);
});

class HomeworkRemindersNotifier extends StateNotifier<HomeworkRemindersState> {
  final Ref _ref;
  bool _loaded = false;

  /// Sérialise les reprogrammations (évite qu'une annulation efface des
  /// rappels qu'un appel concurrent vient de programmer)
  Future<void> _queue = Future.value();

  HomeworkRemindersNotifier(this._ref) : super(const HomeworkRemindersState()) {
    _load();
    _ref.listen<HomeworkState>(homeworkStateProvider, (previous, next) {
      if (previous?.data != next.data) reschedule();
    });
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = state.copyWith(
      homeworkEnabled:
          prefs.getBool(AppConstants.prefHomeworkRemindersEnabled) ?? true,
      testsEnabled: prefs.getBool(AppConstants.prefTestRemindersEnabled) ?? true,
    );
    _loaded = true;
    await reschedule();
  }

  Future<void> setHomeworkEnabled(bool enabled) async {
    state = state.copyWith(homeworkEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefHomeworkRemindersEnabled, enabled);
    if (enabled) await _ensurePermission();
    await reschedule();
  }

  Future<void> setTestsEnabled(bool enabled) async {
    state = state.copyWith(testsEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefTestRemindersEnabled, enabled);
    if (enabled) await _ensurePermission();
    await reschedule();
  }

  /// Demande la permission de notifier (Android 13+) et active le flag global
  Future<void> _ensurePermission() async {
    final notifications = _ref.read(notificationServiceProvider);
    await notifications.initialize();
    await notifications.requestPermissions();
    await notifications.setNotificationsEnabled(true);
  }

  /// Annule puis reprogramme tous les rappels à partir des devoirs chargés
  Future<void> reschedule() {
    _queue = _queue.then((_) => _reschedule());
    return _queue;
  }

  Future<void> _reschedule() async {
    if (!_loaded || kIsWeb) return;

    final notifications = _ref.read(notificationServiceProvider);
    try {
      await notifications.cancelAllReminders();

      final homeworks =
          _ref.read(homeworkStateProvider).data?.homeworks ?? const [];
      final isDemo = _ref.read(authStateProvider).isDemoMode;
      final notificationsOn = await notifications.areNotificationsEnabled();

      if (isDemo || !notificationsOn || homeworks.isEmpty) {
        if (mounted) state = state.copyWith(scheduledCount: 0);
        return;
      }

      final planned = planHomeworkReminders(
        homeworks,
        homeworkReminders: state.homeworkEnabled,
        testReminders: state.testsEnabled,
        now: DateTime.now(),
      );

      // IDs dédiés aux rappels (500000+), distincts des autres notifications
      for (var i = 0; i < planned.length; i++) {
        final r = planned[i];
        await notifications.scheduleReminder(
          id: 500000 + i,
          title: r.title,
          body: r.body,
          when: r.when,
          payload: r.isTest
              ? NotificationService.testReminderPayload
              : NotificationService.homeworkReminderPayload,
        );
      }

      debugPrint('[REMINDERS] ${planned.length} rappel(s) programmé(s)');
      if (mounted) state = state.copyWith(scheduledCount: planned.length);
    } catch (e) {
      debugPrint('[REMINDERS] Erreur de programmation: $e');
    }
  }
}
