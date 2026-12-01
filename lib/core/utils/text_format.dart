/// Mise en forme des libellés venant d'École Directe (souvent en majuscules)

/// « ANGLAIS LV1 » → « Anglais LV1 », « ED. PHYSIQUE & SPORT. » →
/// « Ed. physique & sport. ». Les libellés déjà en casse mixte sont gardés.
String prettySubject(String raw) {
  final text = raw.trim();
  if (text.isEmpty || text != text.toUpperCase()) return text;
  final words = text.toLowerCase().split(' ');
  for (var i = 0; i < words.length; i++) {
    final original = text.split(' ')[i];
    // Sigles avec chiffres (LV1, LV2) : gardés en majuscules
    if (RegExp(r'\d').hasMatch(original)) {
      words[i] = original;
    } else if (i == 0 && words[i].isNotEmpty) {
      words[i] = words[i][0].toUpperCase() + words[i].substring(1);
    }
  }
  return words.join(' ');
}

/// « Mme LECONTE O. » → « Mme Leconte O. »
String prettyPersonName(String raw) {
  return raw.trim().split(' ').map((w) {
    if (w.length <= 2 || w != w.toUpperCase()) return w; // « O. », « Mme »
    return w
        .toLowerCase()
        .split('-')
        .map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1))
        .join('-');
  }).join(' ');
}

/// « 18,5/20 » ; « — » pour une évaluation sans note ni barème (ex. « /0 »)
String gradeLabel(String valeur, String noteSur) {
  final v = valeur.trim();
  final sur = noteSur.trim();
  if (v.isEmpty && (sur.isEmpty || sur == '0')) return '—';
  if (sur.isEmpty || sur == '0') return v;
  return '$v/$sur';
}
