import 'package:calcul_moyenne/features/gamification/presentation/providers/badges_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'la vérification des badges ne crée pas de dépendance circulaire',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(badgesProvider.notifier);
      // Laisse _loadBadges se terminer (il lance déjà une vérification)
      await pumpEventQueue();
      expect(container.read(badgesProvider).isLoading, isFalse);

      // Avant le correctif : CircularDependencyError (assert Riverpod)
      expect(notifier.checkAndUnlockBadges, returnsNormally);
    },
  );
}
