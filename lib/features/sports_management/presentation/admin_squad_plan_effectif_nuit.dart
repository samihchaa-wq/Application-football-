part of 'admin_squad_plan_page.dart';

extension on _EffectifAvatarColumn {
  Widget _groupeNuit(BuildContext context, {required bool ici}) {
    final owner = context.findAncestorStateOfType<_AdminSquadPlanPageState>();
    final choisi = owner == null
        ? null
        : _EffectifTapSelection.selectedFor(
            owner: owner,
            matchId: owner._selectedMatchId,
          );
    // Une cloche par joueur : deux colonnes, pour que le doigt la trouve.
    final cloches = onRelance != null && !(owner?._locked ?? locked);
    return GroupeNuit(
      titre: title,
      nombre: countCoachApart
          ? players.where((p) => !p.isCoach).length
          : players.length,
      teinte: switch (color) {
        _effectifConvokedColor => NuitTeinte.vert,
        _effectifWaitlistColor => NuitTeinte.or,
        _effectifAbsentColor => NuitTeinte.bordeaux,
        _ => NuitTeinte.ardoise,
      },
      ici: ici,
      colonnes: cloches ? 2 : 3,
      joueurs: [
        for (final p in [
          ...players.where((p) => p.isCoach),
          ...players.where((p) => !p.isCoach),
        ])
          _joueurNuit(context, p, owner, choisi, cloches),
      ],
    );
  }

  JoueurNuit _joueurNuit(
    BuildContext context,
    ConvocationPlayer p,
    _AdminSquadPlanPageState? owner,
    ConvocationPlayer? choisi,
    bool cloches,
  ) {
    final fige = locked || owner == null || p.isCoach;
    return JoueurNuit(
      key: ValueKey('effectif-player-${p.participantId}'),
      id: p.participantId,
      nom: p.shortName,
      nomDeFamille: p.lastName,
      photoUrl: p.photoUrl,
      gardien: p.isGoalkeeper,
      coach: p.isCoach,
      choisi: choisi?.participantId == p.participantId,
      retire: p.isGuest && !fige && onRemoveGuest != null,
      onTap: fige
          ? null
          : p.isGuest
              ? (onRemoveGuest == null ? null : () => onRemoveGuest!(p))
              : () => _EffectifTapSelection.toggle(
                    owner: owner,
                    matchId: owner._selectedMatchId,
                    player: p,
                  ),
      surRelance:
          cloches && !p.isGuest && !p.isCoach ? () => onRelance!(p) : null,
      relances: cloches && !p.isCoach
          ? owner?._reminders
                  ?.playerFor(p.seasonPlayerId)
                  ?.manualReminderCount ??
              0
          : 0,
      enveloppe: draggable && !fige && !p.isGuest
          ? (child) => _deplacable(
                context,
                p,
                tile: DecoratedBox(
                  decoration: BoxDecoration(
                    color: NuitCouleurs.sol,
                    borderRadius:
                        BorderRadius.circular(NuitMesures.rayonBouton),
                  ),
                  child: JoueurNuit(
                    id: '',
                    nom: p.shortName,
                    photoUrl: p.photoUrl,
                    gardien: p.isGoalkeeper,
                  ),
                ),
                child: child,
              )
          : null,
    );
  }
}

/// La hauteur des quatre commandes en haut de l'effectif.
const _hautCommande = 48.0;

extension on _AdminSquadPlanPageState {
  /// L'onglet Effectif du nouveau design : le panneau, puis les groupes.
  Widget _effectifNuit(
    List<Widget> groupes, {
    required int limite,
    required int convoques,
  }) {
    final aRelancer = _locked || !(_reminders?.canRemind ?? false)
        ? 0
        : _reminders!.noResponseCount;
    final invite = NuitBouton.noir(
      'Ajouter un invité',
      haut: _hautCommande,
      onTap: _locked ? null : _addGuest,
    );
    final tous = aRelancer == 0
        ? null
        : _RelancerTous(nombre: aRelancer, onTap: _sendReminder);
    return VolsNuit(
      groupes: {
        for (final (titre, joueurs) in [
          ('conv', _convokedPlayers),
          ('att', _waitlistedPlayers),
          ('abs', _absentPlayers),
          ('sans', _unansweredPlayers),
        ])
          for (final j in joueurs) j.participantId: titre,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NuitBulle(
            interieur: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isInternalMatch) ...[
                  NuitDuo(
                    _limiteNuit(),
                    NuitBouton.noir(
                      'Liste d’attente',
                      haut: _hautCommande,
                      onTap: () => context.push('/admin/waitlist'),
                    ),
                    ecart: 8,
                  ),
                  const SizedBox(height: 8),
                ],
                if (tous == null) invite else NuitDuo(invite, tous, ecart: 8),
                if (_locked)
                  const AvertiNuit(
                    'Effectif verrouillé au coup d’envoi.',
                    icone: NuitIcones.cadenas,
                    couleur: NuitCouleurs.gris,
                  )
                else if (!_isInternalMatch &&
                    _validatedSquadLimit(showError: false) == null)
                  const AvertiNuit('Limite : entre 1 et 30')
                else if (!_isInternalMatch && convoques > limite)
                  AvertiNuit(
                    '$convoques joueurs pour une limite de $limite.',
                  ),
              ],
            ),
          ),
          PanDroit(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: groupes,
            ),
          ),
        ],
      ),
    );
  }

  Widget _limiteNuit() => Opacity(
        opacity: _locked ? .45 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: _hautCommande),
          padding: const EdgeInsets.fromLTRB(14, 6, 7, 6),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: Text('Limite', style: NuitTexte.texte),
                ),
              ),
              Semantics(
                label: 'Limite',
                child: SizedBox(
                  width: 52 * MediaQuery.textScalerOf(context).scale(1),
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    includeSemantics: false,
                    onFocusChange: _limitFocusChanged,
                    child: TextField(
                      key: const ValueKey('effectif-limite'),
                      controller: _limitController,
                      enabled: !_locked,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte.enDemi,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: NuitTeinte.ardoise.bandeau,
                        contentPadding: const EdgeInsets.symmetric(vertical: 7),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: _limitChanged,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// « Relancer tous », avec le nombre de joueurs concernés.
class _RelancerTous extends StatelessWidget {
  const _RelancerTous({required this.nombre, required this.onTap});

  final int nombre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: 'Relancer tous, $nombre',
        excludeSemantics: true,
        onTap: onTap,
        child: NuitAppui(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: _hautCommande),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: NuitCouleurs.rouge,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 9,
              children: [
                Flexible(
                  child: Text(
                    'Relancer tous',
                    textAlign: TextAlign.center,
                    style: NuitTexte.texte.enFort.copyWith(color: Colors.white),
                  ),
                ),
                Container(
                  constraints:
                      const BoxConstraints(minWidth: 25, minHeight: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .34),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      '$nombre',
                      style:
                          NuitTexte.petit.enDemi.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// « Ajouter un invité » : son prénom, son nom, et s'il garde les buts.
class _InviteNuit extends StatefulWidget {
  const _InviteNuit();

  @override
  State<_InviteNuit> createState() => _InviteNuitState();
}

class _InviteNuitState extends State<_InviteNuit> {
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _ici = FocusNode();
  bool _gardien = false;

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _ici.dispose();
    super.dispose();
  }

  void _ajoute() {
    final prenom = _prenom.text.trim();
    if (prenom.isEmpty) return _ici.requestFocus();
    Navigator.pop(context, _GuestInput(prenom, _nom.text.trim(), _gardien));
  }

  @override
  Widget build(BuildContext context) => NuitBoite(
        titre: 'Ajouter un invité',
        contenu: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitChamp(
              nom: 'Prénom *',
              leger: true,
              controleur: _prenom,
              focus: _ici,
              autofocus: true,
              majuscules: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            NuitChamp(
              nom: 'Nom facultatif',
              leger: true,
              controleur: _nom,
              majuscules: TextCapitalization.words,
            ),
            const SizedBox(height: 8),
            NuitInterrupteur(
              texte: 'Gardien',
              valeur: _gardien,
              onChange: (v) => setState(() => _gardien = v),
            ),
          ],
        ),
        bas: NuitDuo(
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge('Ajouter', onTap: _ajoute),
        ),
      );
}
