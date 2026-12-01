import 'package:calcul_moyenne/core/utils/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matières', () {
    expect(prettySubject('ANGLAIS LV1'), 'Anglais LV1');
    expect(prettySubject('PHYSIQUE-CHIMIE'), 'Physique-chimie');
    expect(prettySubject('ED. PHYSIQUE & SPORT.'), 'Ed. physique & sport.');
    expect(prettySubject('Découverte Professionnelle'), 'Découverte Professionnelle');
  });

  test('professeurs', () {
    expect(prettyPersonName('Mme LECONTE O.'), 'Mme Leconte O.');
    expect(prettyPersonName('M. RIANCHO-DUPONT L.'), 'M. Riancho-Dupont L.');
  });
}
