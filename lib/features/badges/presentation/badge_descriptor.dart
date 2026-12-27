/// Ce qu'un emblème annonce sous son illustration : le critère mesuré, et la
/// temporalité sur laquelle il l'est. Les deux tiennent sur deux lignes
/// distinctes du socle, jamais sur une seule.
class BadgeDescriptor {
  const BadgeDescriptor(this.label, [this.period, this.compactTitle = false]);

  /// Titre plus petit (badges du Ballon d'or : nom de catégorie + année).
  final bool compactTitle;

  /// Le critère : `BUTS`, `MATCHS`, `TRIPLÉ`, `MACHINE À BUTS`…
  final String label;

  /// La temporalité : `SAISON`, `CARRIÈRE`… `null` quand le critère se suffit
  /// à lui-même (un exploit n'a pas de période).
  final String? period;
}

BadgeDescriptor badgeDescriptorFor({
  String? code,
  String? metric,
  String? category,
  String? name,
  int? year,
}) {
  final customName = name?.trim();
  if (code?.startsWith('ballondor_') == true &&
      customName?.isNotEmpty == true) {
    // Badge du Ballon d'or : nom de la catégorie, année de la victoire en
    // dessous (rien quand elle n'est pas connue).
    return BadgeDescriptor(
      customName!.toUpperCase(),
      year == null ? null : '$year',
      true,
    );
  }
  if (code?.startsWith('custom_') == true && customName?.isNotEmpty == true) {
    // Le nom d'un badge mystère est saisi librement : il est écrit en
    // majuscules sur le socle, comme tous les autres critères.
    return BadgeDescriptor(customName!.toUpperCase());
  }
  final raw = _rawDescriptorFor(code: code, metric: metric, category: category);
  final parts = raw.split(' · ');
  if (parts.length == 2) return BadgeDescriptor(parts.first, parts.last);
  return BadgeDescriptor(raw);
}

String _rawDescriptorFor({
  String? code,
  String? metric,
  String? category,
}) {
  switch (metric) {
    case 'matches_played_season':
      return 'MATCHS · SAISON';
    case 'matches_played':
      return 'MATCHS · CARRIÈRE';
    case 'goals_season':
      return 'BUTS · SAISON';
    case 'goals':
      return 'BUTS · CARRIÈRE';
    case 'assists_season':
      return 'PASSES D. · SAISON';
    case 'assists':
      return 'PASSES D. · CARRIÈRE';
    case 'wins_season':
      return 'VICTOIRES · SAISON';
    case 'wins':
      return 'VICTOIRES · CARRIÈRE';
    case 'clean_sheets_season':
      return 'CLEAN SHEETS · SAISON';
    case 'clean_sheets':
      return 'CLEAN SHEETS · CARRIÈRE';
    case 'mvp':
      return 'HDM · CARRIÈRE';
    case 'app_days':
      return 'JOURS · SUR L’APPLI';
    case 'max_match_goals':
      if (code == 'max_match_goals__3') return 'TRIPLÉ';
      if (code == 'max_match_goals__4') return 'QUADRUPLÉ';
      if (code == 'max_match_goals__5') return 'QUINTUPLÉ';
      return 'EXPLOIT BUTEUR';
    case 'max_match_assists':
      if (code == 'max_match_assists__3') return 'TRIPLE PASSE';
      return 'EXPLOIT PASSEUR';
    case 'bet_against_grinta':
      return 'AVOCAT DU DIABLE';
    case 'title_most_present':
      return 'FIDÈLE AU POSTE · SAISON';
    case 'title_top_scorer':
      return 'MACHINE À BUTS · SAISON';
    case 'title_top_assists':
      return 'BAGUETTE MAGIQUE · SAISON';
    case 'title_best_winrate':
      return 'PORTE-BONHEUR · SAISON';
    case 'title_mvp_king':
      return 'HDM · SAISON';
    case 'title_best_pred_match':
      return 'LE VISIONNAIRE · SAISON';
    case 'title_best_pred_player':
      return 'L’ANALYSTE · SAISON';
    case 'title_best_pred_overall':
      return 'LE CERVEAU · SAISON';
  }
  switch (code) {
    case 'exploit_remplace_gardien':
      return 'GARDIEN D’UN SOIR';
    case 'exploit_penalty_provoque':
      return 'PENALTY CONCÉDÉ';
    case 'exploit_penalty_subi':
      return 'PENALTY OBTENU';
    case 'exploit_but_vainqueur_tardif':
      return 'BUTEUR DÉCISIF';
    case 'exploit_csc':
      return 'CONTRE SON CAMP';
    case 'role_president':
      return 'PRÉSIDENCE';
    case 'role_coach':
      return 'COACH';
    case 'role_goalkeeper':
      return 'GARDIEN';
  }
  if (category == 'palmares') return 'PALMARÈS';
  if (category == 'faits_de_jeu') return 'FAIT DE JEU';
  if (category == 'pronos_all_time') return 'PRONOSTIC · CARRIÈRE';
  return 'BADGE';
}
