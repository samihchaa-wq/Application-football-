import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// Les morceaux propres à « Ajouter des matchs passés », nouveau design.

Widget tetePassee(HistoryPlayer p, double taille) => PlayerAvatar(
      photoUrl: p.photoUrl,
      name: p.displayName,
      isGoalkeeper: p.isGoalkeeper,
      size: taille,
    );

/// Le poste en toutes lettres.
String nomDuPoste(String code, FootballFormation formation) {
  // À trois au milieu, « Milieu gauche » suffit. À quatre, il y en a deux.
  final axial = formation.slots.any((s) => s.label == 'MG') ? ' axial' : '';
  return switch (code) {
    'GB' => 'Gardien',
    'DG' => 'Arrière gauche',
    'DCG' => 'Défenseur gauche',
    'DC' => 'Défenseur central',
    'DCD' => 'Défenseur droit',
    'DD' => 'Arrière droit',
    'MDC' => 'Milieu défensif',
    'MDG' => 'Milieu défensif gauche',
    'MDD' => 'Milieu défensif droit',
    'MG' => 'Milieu gauche',
    'MCG' => 'Milieu$axial gauche',
    'MC' => 'Milieu axial',
    'MCD' => 'Milieu$axial droit',
    'MD' => 'Milieu droit',
    'MOC' => 'Milieu offensif',
    'MOG' => 'Milieu offensif gauche',
    'MOD' => 'Milieu offensif droit',
    'AG' => 'Ailier gauche',
    'AD' => 'Ailier droit',
    'BU' => 'Buteur',
    'BUG' => 'Attaquant gauche',
    'BUD' => 'Attaquant droit',
    _ => code,
  };
}

/// Les deux scores, côte à côte ; l'un sous l'autre en très grand texte.
class NuitScorePasse extends StatelessWidget {
  const NuitScorePasse({
    required this.club,
    required this.adversaire,
    required this.pour,
    required this.contre,
    required this.onPour,
    required this.onContre,
    super.key,
  });

  final String club;
  final String adversaire;
  final int pour;
  final int contre;
  final ValueChanged<int> onPour;
  final ValueChanged<int> onContre;

  Widget _cote(String nom, int valeur, ValueChanged<int> onChange, Key cle) =>
      Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(nom, textAlign: TextAlign.center, style: NuitTexte.texte),
          const SizedBox(height: 8),
          NuitCompteur(
            key: cle,
            nom: 'Buts, $nom',
            valeur: valeur,
            grand: true,
            onChange: onChange,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _cote(
                  club,
                  pour,
                  onPour,
                  const Key('history-score-for'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _cote(
                  adversaire,
                  contre,
                  onContre,
                  const Key('history-score-against'),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Une tête, un prénom : quatre par ligne. Vert quand le joueur est présent ;
/// un cadre blanc quand on n'en choisit qu'un ([un]).
class NuitTetes extends StatelessWidget {
  const NuitTetes({
    required this.joueurs,
    required this.choisi,
    required this.onTap,
    required this.cle,
    this.un = false,
    super.key,
  });

  final List<HistoryPlayer> joueurs;
  final bool Function(HistoryPlayer) choisi;
  final ValueChanged<HistoryPlayer> onTap;
  final String cle;
  final bool un;

  Widget _tete(HistoryPlayer p) {
    final oui = choisi(p);
    return Semantics(
      key: ValueKey('$cle-${p.key}'),
      container: true,
      button: true,
      selected: oui,
      label: p.displayName,
      excludeSemantics: true,
      onTap: () => onTap(p),
      child: NuitAppui(
        onTap: () => onTap(p),
        echelle: .93,
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.fromLTRB(2, 7, 2, 6),
          decoration: BoxDecoration(
            color: oui && !un ? NuitTeinte.vert.bandeau : NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          foregroundDecoration: oui && un
              ? BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              tetePassee(p, 46),
              const SizedBox(height: 4),
              Text(
                p.displayName,
                textAlign: TextAlign.center,
                style: NuitTexte.petit.copyWith(height: 17 / 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Prénoms longs et grand texte : trois ou deux têtes par ligne.
    final t = MediaQuery.textScalerOf(context).scale(10) / 10;
    final n = t > 1.45
        ? 2
        : t > 1.15
            ? 3
            : 4;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          for (var i = 0; i < joueurs.length; i += n) ...[
            if (i > 0) const SizedBox(height: 6),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + n; j++) ...[
                    if (j > i) const SizedBox(width: 6),
                    Expanded(
                      child: j < joueurs.length
                          ? _tete(joueurs[j])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// « Ancien joueur » : rend le nom écrit, ou rien.
Future<String?> nuitAncienJoueur(
  BuildContext context, {
  required bool Function(String nom) dejaLa,
}) =>
    nuitFeuilleLibre<String>(
      context,
      contenu: (_) => _AncienJoueur(dejaLa: dejaLa),
    );

class _AncienJoueur extends StatefulWidget {
  const _AncienJoueur({required this.dejaLa});

  final bool Function(String nom) dejaLa;

  @override
  State<_AncienJoueur> createState() => _AncienJoueurState();
}

class _AncienJoueurState extends State<_AncienJoueur> {
  final _nom = TextEditingController();
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  void _ajoute() {
    final nom = _nom.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final erreur = nom.length < 2
        ? 'Écris son prénom et son nom.'
        : widget.dejaLa(nom)
            ? 'Ce joueur est déjà dans la liste.'
            : null;
    if (erreur == null) return Navigator.pop(context, nom);
    setState(() => _erreur = erreur);
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Ancien joueur', style: NuitTexte.grand),
          ),
          const SizedBox(height: 8),
          Text(
            'Un joueur qui n’est plus dans l’effectif.',
            style: NuitTexte.texte.enGris,
          ),
          const SizedBox(height: 14),
          NuitChamp(
            nom: 'Prénom et nom',
            controleur: _nom,
            erreur: _erreur,
            autofocus: true,
            majuscules: TextCapitalization.words,
            champKey: const Key('history-former-player-name'),
            surChange: (_) {
              if (_erreur != null) setState(() => _erreur = null);
            },
            surEnvoi: (_) => _ajoute(),
          ),
          const SizedBox(height: 20),
          NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: () => Navigator.pop(context),
            ),
            NuitBouton.rouge('Ajouter', onTap: _ajoute),
          ),
        ],
      );
}
