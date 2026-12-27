part of 'admin_waitlist_page.dart';

/// Ce que fait l'ordre de la liste, selon le réglage du club.
String _regleDeLaListe() => switch (ClubRules.waitlistMode) {
      WaitlistMode.adminChoice => 'L’admin choisit les joueurs retenus.',
      _ when !ClubRules.waitlistPriorityEnabled =>
        'Les +1 n’influencent pas les convocations.',
      WaitlistMode.arrivalOrder =>
        'Les +1 influencent les convocations automatiques.',
      WaitlistMode.lastSeasonAttendance =>
        'S’il y a trop de présents, les premiers de la liste attendent.',
    };

class _EntetesNuit extends StatelessWidget {
  const _EntetesNuit();

  @override
  Widget build(BuildContext context) => Container(
        color: NuitTeinte.ardoise.bandeau,
        padding: const EdgeInsets.symmetric(
          horizontal: NuitMesures.marge,
          vertical: 7,
        ),
        child: Row(
          children: [
            Text('Joueur', style: NuitTexte.petit),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Fois en attente cette saison',
                textAlign: TextAlign.right,
                style: NuitTexte.petit,
              ),
            ),
          ],
        ),
      );
}

class _LigneAttenteNuit extends StatelessWidget {
  const _LigneAttenteNuit({
    required this.rang,
    required this.entry,
    required this.joueur,
    required this.nombre,
    required this.surTouche,
  });

  final int rang;
  final SportWaitlistEntry entry;
  final RosterPlayer? joueur;
  final int nombre;

  /// Absent : la liste se lit, elle ne se modifie pas.
  final ValueChanged<int>? surTouche;

  @override
  Widget build(BuildContext context) {
    final nom = entry.displayName;
    final dessous = surTouche != null && boutonsDessous(context);
    final infos = Text.rich(
      TextSpan(
        text: nom,
        style: NuitTexte.texte,
        children: [
          TextSpan(
            text: entry.previousSeasonMatchCount > 0
                ? '\n${AppFormats.counted(
                    entry.previousSeasonAttendanceCount,
                    'présence',
                  )} la saison passée'
                : '\nPas là la saison passée',
            style: NuitTexte.petit.enGris,
          ),
        ],
      ),
    );
    final pas = surTouche == null
        ? ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 34),
            child: Text(
              '$nombre',
              key: ValueKey('waitlist-count-${entry.seasonPlayerId}'),
              textAlign: TextAlign.center,
              style: NuitTexte.grand.enFort.enChiffres,
            ),
          )
        : _PasNuit(
            id: entry.seasonPlayerId,
            nom: nom,
            nombre: nombre,
            surTouche: surTouche!,
          );
    return Container(
      // Opaque : pendant qu'il glisse, un joueur passe devant les autres.
      decoration: BoxDecoration(
        color: NuitTeinte.ardoise.fond,
        border: rang == 1
            ? null
            : const Border(top: BorderSide(color: NuitCouleurs.trait)),
      ),
      constraints: BoxConstraints(minHeight: rang == 1 ? 62 : 63),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(20),
            child: Text(
              '$rang',
              textAlign: TextAlign.center,
              style: NuitTexte.texte.enDemi.enChiffres,
            ),
          ),
          const SizedBox(width: 8),
          ExcludeSemantics(
            child: joueur == null
                ? PlayerAvatar(
                    photoUrl: null, name: nom, size: 38, fallbackScale: 1)
                : photoEffectif(joueur!, taille: 38),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: dessous
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [infos, const SizedBox(height: 6), pas],
                  )
                : infos,
          ),
          if (!dessous) ...[const SizedBox(width: 8), pas],
        ],
      ),
    );
  }
}

class _PasNuit extends StatelessWidget {
  const _PasNuit({
    required this.id,
    required this.nom,
    required this.nombre,
    required this.surTouche,
  });

  final String id;
  final String nom;
  final int nombre;
  final ValueChanged<int> surTouche;

  Widget _bouton(String cle, IconData icone, String dit, VoidCallback? onTap) =>
      Semantics(
        key: ValueKey('waitlist-$cle-$id'),
        container: true,
        button: true,
        enabled: onTap != null,
        label: '$dit, $nom',
        child: NuitAppui(
          echelle: .82,
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? .35 : 1,
            child: SizedBox(
              width: 44,
              height: 46,
              child: ExcludeSemantics(child: Icon(icone, size: 24)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: NuitCouleurs.sol,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bouton(
              'decrement',
              NuitIcones.moins,
              'Moins',
              nombre > 0 ? () => surTouche(-1) : null,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24),
              child: Semantics(
                liveRegion: true,
                label: 'Fois en attente, $nom : $nombre',
                excludeSemantics: true,
                child: Text(
                  '$nombre',
                  key: ValueKey('waitlist-count-$id'),
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte.enDemi,
                ),
              ),
            ),
            _bouton('increment', NuitIcones.plus, 'Plus', () => surTouche(1)),
          ],
        ),
      );
}

/// Une ligne qui change de place dans sa colonne y va en glissant.
class _Glisse extends StatefulWidget {
  const _Glisse({required this.child, super.key});

  final Widget child;

  @override
  State<_Glisse> createState() => _GlisseState();
}

class _GlisseState extends State<_Glisse> with SingleTickerProviderStateMixin {
  late final _va = AnimationController(
    vsync: this,
    duration: NuitMouvement.duree,
    value: 1,
  );

  @override
  void dispose() {
    _va.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PlaceGlissee(
        va: _va,
        calme: NuitMouvement.calme(context),
        child: widget.child,
      );
}

class _PlaceGlissee extends SingleChildRenderObjectWidget {
  const _PlaceGlissee({
    required this.va,
    required this.calme,
    required super.child,
  });

  final AnimationController va;
  final bool calme;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduGlisse(va)..calme = calme;

  @override
  void updateRenderObject(BuildContext context, _RenduGlisse renderObject) =>
      renderObject.calme = calme;
}

class _RenduGlisse extends RenderProxyBox {
  _RenduGlisse(this.va);

  final AnimationController va;
  bool calme = false;
  double? _place;
  double _ecart = 0;
  bool _part = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    va.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    va.removeListener(markNeedsPaint);
    super.detach();
  }

  double get _reste =>
      _part ? _ecart : _ecart * (1 - NuitMouvement.doux.transform(va.value));

  @override
  void paint(PaintingContext context, Offset offset) {
    final y = (parentData! as BoxParentData).offset.dy;
    if (_place != null && _place != y && !calme) {
      // Il part d'où on le voyait, même s'il glissait déjà.
      _ecart = _place! + _reste - y;
      if (!_part) {
        _part = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _part = false;
          if (attached) va.forward(from: 0);
        });
      }
    }
    _place = y;
    super.paint(context, offset + Offset(0, _reste));
  }
}
