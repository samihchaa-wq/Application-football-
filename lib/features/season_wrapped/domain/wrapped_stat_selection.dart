/// Catégories qui peuvent être affichées dans le bilan de saison.
/// Un masque de bits permet un réglage par club, sans modifier les statistiques.
enum WrappedStatOption {
  matches(1, 'Matchs joués', 'Participations pendant l’année'),
  results(2, 'Victoires, nuls, défaites', 'Bilan collectif pendant tes matchs'),
  winRate(4, 'Pourcentage de victoires', 'Taux de victoire et classement'),
  goals(8, 'Buts', 'Nombre de buts marqués'),
  motm(16, 'Homme du match', 'Récompenses de l’équipe'),
  cleanSheets(32, 'Matchs sans encaisser', 'Rencontres avec zéro but encaissé'),
  position(64, 'Postes et polyvalence', 'Postes occupés et diversité'),
  responsiveness(128, 'Réactivité', 'Temps de réponse aux disponibilités'),
  badges(256, 'Badges', 'Badges obtenus pendant l’année'),
  assists(512, 'Passes décisives', 'Passes décisives de l’année'),
  streak(1024, 'Plus longue série', 'Matchs d’affilée avec l’équipe'),
  duo(2048, 'Duo gagnant', 'Le coéquipier avec qui tu gagnes le plus'),
  predictions(4096, 'Pronostics', 'Bons pronostics et scores exacts'),
  votedFor(8192, 'Ton Homme du match', 'Celui pour qui tu as le plus voté'),
  fan(16384, 'Ton premier supporter', 'Celui qui a le plus voté pour toi'),
  xi(32768, 'Onze type', 'L’équipe de l’année du club');

  const WrappedStatOption(this.bit, this.label, this.description);

  final int bit;
  final String label;
  final String description;

  static const int allMask = 65535;

  bool enabledIn(int mask) => (mask & bit) != 0;
}
