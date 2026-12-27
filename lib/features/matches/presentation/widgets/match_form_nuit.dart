import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/name_compare.dart';

/// Les morceaux communs aux formulaires de match, aux matchs passés et aux
/// équipes et stades, dans le nouveau design.

/// « 21h00 ».
String nuitHeure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}h${d.minute.toString().padLeft(2, '0')}';

const _semaine = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

/// « vendredi 25 décembre ».
String nuitJourSemaine(DateTime d, {bool jourSeul = false}) {
  return '${jourSeul ? '' : '${_semaine[d.weekday - 1]} '}'
      '${d.day == 1 ? '1er' : d.day}\u00A0${nuitMois[d.month - 1]}'
      '${nuitAnneeEvidente(d) ? '' : '\u00A0${d.year}'}';
}

String nuitMajuscule(String t) =>
    t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);

/// Deux ou trois boutons de même taille, côte à côte.
class NuitGrille extends StatelessWidget {
  const NuitGrille(
    this.enfants, {
    this.colonnes = 2,
    this.larges = false,
    this.dehors = const EdgeInsets.fromLTRB(10, 0, 10, 10),
    super.key,
  });

  final List<Widget> enfants;
  final int colonnes;

  /// Des textes longs : l'un sous l'autre quand le texte est très agrandi.
  final bool larges;
  final EdgeInsets dehors;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Texte très agrandi sur un petit écran : moins de colonnes, aucun mot
    // coupé.
    final serre = media.textScaler.scale(1) > 1.35 && media.size.width < 500;
    final n = serre && (larges || colonnes > 2) ? 1 : colonnes;
    return Padding(
      padding: dehors,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < enfants.length; i += n) ...[
            if (i > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + n; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(
                      child: j < enfants.length
                          ? enfants[j]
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

/// Des choix par groupe dans une feuille longue, chacun sous son nom.
class NuitGroupes extends StatelessWidget {
  const NuitGroupes(this.groupes, {super.key});

  final List<(String, List<Widget>)> groupes;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (nom, choix) in groupes)
            if (choix.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  nom,
                  style: NuitTexte.petit.enGris.copyWith(height: 21 / 15),
                ),
              ),
              NuitGrille(choix, dehors: EdgeInsets.zero),
            ],
        ],
      );
}

/// Un choix à faire : le nom en petit, ce qui est choisi dessous. Le toucher
/// ouvre une feuille.
class NuitChoix extends StatelessWidget {
  const NuitChoix({
    required this.nom,
    required this.onTap,
    this.valeur,
    this.icone = NuitIcones.suiv,
    this.erreur,
    super.key,
  });

  final String nom;
  final String? valeur;
  final IconData icone;
  final String? erreur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final v = valeur ?? '';
    final choix = Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: v.isEmpty ? nom : '$nom : $v',
      excludeSemantics: true,
      onTap: onTap,
      child: NuitAppui(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(NuitMesures.marge, 6, 10, 6),
          decoration: BoxDecoration(
            color: NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          foregroundDecoration: erreur == null
              ? null
              : BoxDecoration(
                  border: Border.all(color: NuitCouleurs.perdu, width: 3),
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (v.isNotEmpty) Text(nom, style: NuitTexte.petit.enGris),
                    Text(v.isEmpty ? nom : v, style: NuitTexte.texte),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(icone, size: 22, color: NuitCouleurs.gris),
            ],
          ),
        ),
      ),
    );
    if (erreur == null) return choix;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        choix,
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
          child: Semantics(
            liveRegion: true,
            child: Text(erreur!, style: NuitTexte.petit.enGris),
          ),
        ),
      ],
    );
  }
}

/// Le titre d'un choix, à l'intérieur d'une bulle.
class NuitSousTitre extends StatelessWidget {
  const NuitSousTitre(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Text(texte, style: NuitTexte.texte.copyWith(height: 22 / 18)),
      );
}

/// Une précision sous un choix.
class NuitPrecision extends StatelessWidget {
  const NuitPrecision(this.texte,
      {this.alerte = false, this.haut = 0, super.key});

  final String texte;
  final bool alerte;
  final double haut;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(14, haut, 14, 12),
        child: Text(
          texte,
          style: alerte
              ? NuitTexte.petit.copyWith(color: NuitCouleurs.ambre)
              : NuitTexte.petit.enGris,
        ),
      );
}

/// Un mot ou un nombre qui change : le nouveau glisse en place, d'en dessous
/// s'il monte, d'au-dessus s'il descend.
class NuitRoule extends StatefulWidget {
  const NuitRoule({
    required this.texte,
    required this.style,
    this.nombre,
    super.key,
  });

  final String texte;
  final TextStyle style;
  final num? nombre;

  @override
  State<NuitRoule> createState() => _NuitRouleState();
}

class _NuitRouleState extends State<NuitRoule>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    value: 1,
  );
  double _sens = 1;

  @override
  void didUpdateWidget(NuitRoule ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.texte == widget.texte) return;
    final a = ancien.nombre, b = widget.nombre;
    _sens = a != null && b != null && b < a ? -1 : 1;
    if (!NuitMouvement.calme(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, enfant) {
          final t = NuitMouvement.doux.transform(_c.value);
          return Transform.translate(
            offset: Offset(0, 8 * _sens * (1 - t)),
            child: Opacity(opacity: t.clamp(0, 1), child: enfant),
          );
        },
        child: Semantics(
          liveRegion: true,
          child: Text(
            widget.texte,
            style: widget.style.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
}

/// Moins, un nombre, plus. Le changement est donné tout de suite.
class NuitCompteur extends StatelessWidget {
  const NuitCompteur({
    required this.nom,
    required this.valeur,
    required this.onChange,
    this.min = 0,
    this.max = 99,
    this.vide,
    this.grand = false,
    this.moinsKey,
    this.plusKey,
    super.key,
  });

  /// Lu par le lecteur d'écran ; écrit ailleurs.
  final String nom;
  final int? valeur;
  final ValueChanged<int>? onChange;
  final int min;
  final int max;

  /// Ce que vaut « plus » quand rien n'est encore choisi.
  final int? vide;
  final bool grand;
  final Key? moinsKey;
  final Key? plusKey;

  Widget _bouton(IconData icone, String mot, int? v, Key? cle) {
    final appui = v == null || onChange == null ? null : () => onChange!(v);
    return Semantics(
      key: cle,
      container: true,
      button: true,
      enabled: appui != null,
      label: '$mot, $nom',
      excludeSemantics: true,
      onTap: appui,
      child: NuitAppui(
        onTap: appui,
        echelle: .82,
        child: Opacity(
          opacity: appui == null ? .35 : 1,
          child: SizedBox(width: 44, height: 46, child: Icon(icone, size: 24)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = valeur;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: NuitCouleurs.sol,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _bouton(
            NuitIcones.moins,
            'Moins',
            v == null || v <= min ? null : v - 1,
            moinsKey,
          ),
          SizedBox(
            width: 36,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: NuitRoule(
                texte: v == null ? '–' : '$v',
                nombre: v,
                style: grand ? NuitTexte.grand : NuitTexte.texte.enDemi,
              ),
            ),
          ),
          _bouton(
            NuitIcones.plus,
            'Plus',
            v == null
                ? vide
                : v >= max
                    ? null
                    : v + 1,
            plusKey,
          ),
        ],
      ),
    );
  }
}

/// Une ligne : une photo, un nom, une précision, puis moins et plus.
class NuitLigneCompteur extends StatelessWidget {
  const NuitLigneCompteur({
    required this.nom,
    required this.compteur,
    this.dit,
    this.avant,
    super.key,
  });

  final String nom;
  final String? dit;
  final Widget? avant;
  final NuitCompteur compteur;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.fromLTRB(NuitMesures.marge, 6, 10, 6),
        child: Row(
          children: [
            if (avant != null) ...[avant!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nom, style: NuitTexte.texte),
                  if (dit != null) Text(dit!, style: NuitTexte.petit.enGris),
                ],
              ),
            ),
            const SizedBox(width: 12),
            compteur,
          ],
        ),
      );
}

/// La recherche : une gélule avec sa loupe. [dedans] : dans une feuille.
class NuitRecherche extends StatelessWidget {
  const NuitRecherche({
    required this.controleur,
    this.exemple = 'Rechercher',
    this.dedans = false,
    this.actif = true,
    this.champKey,
    super.key,
  });

  final TextEditingController controleur;
  final String exemple;
  final bool dedans;
  final bool actif;
  final Key? champKey;

  @override
  Widget build(BuildContext context) {
    final rond = BorderRadius.circular(25);
    OutlineInputBorder tour([BorderSide trait = BorderSide.none]) =>
        OutlineInputBorder(borderRadius: rond, borderSide: trait);
    return Padding(
      padding: dedans
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
      child: Semantics(
        label: exemple,
        child: TextField(
          key: champKey,
          controller: controleur,
          enabled: actif,
          autocorrect: false,
          textInputAction: TextInputAction.search,
          style: NuitTexte.texte,
          decoration: InputDecoration(
            hintText: exemple,
            hintStyle: NuitTexte.texte.enGris,
            filled: true,
            fillColor: dedans ? NuitCouleurs.sol : NuitTeinte.ardoise.fond,
            constraints: const BoxConstraints(minHeight: 50),
            contentPadding: const EdgeInsets.fromLTRB(0, 15, 14, 14),
            // Flutter ajoute quatre points après l'icône.
            prefixIconConstraints: const BoxConstraints(minWidth: 42),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 13, right: 5),
              child: Icon(
                NuitIcones.chercher,
                size: 24,
                color: NuitCouleurs.gris,
              ),
            ),
            border: tour(),
            enabledBorder: tour(),
            disabledBorder: tour(),
            focusedBorder:
                tour(const BorderSide(color: Colors.white, width: 3)),
          ),
        ),
      ),
    );
  }
}

/// Une adresse : elle passe à la ligne quand elle est longue.
class NuitAdresse extends StatelessWidget {
  const NuitAdresse({
    required this.nom,
    required this.controleur,
    this.actif = true,
    this.max = 300,
    this.validateur,
    this.surChange,
    this.champKey,
    super.key,
  });

  final String nom;
  final TextEditingController controleur;
  final bool actif;
  final int max;
  final ValueChanged<String>? surChange;
  final FormFieldValidator<String>? validateur;
  final Key? champKey;

  @override
  Widget build(BuildContext context) => NuitCadre(
        nom: nom,
        child: Semantics(
          label: nom,
          child: TextFormField(
            key: champKey,
            controller: controleur,
            enabled: actif,
            onChanged: surChange,
            minLines: 1,
            maxLines: 3,
            maxLength: max,
            keyboardType: TextInputType.streetAddress,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            autofillHints: const [AutofillHints.fullStreetAddress],
            validator: validateur,
            errorBuilder: (_, mot) => Transform.translate(
              offset: const Offset(-NuitMesures.marge, 0),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  mot,
                  style: NuitTexte.petit.copyWith(color: NuitCouleurs.non),
                ),
              ),
            ),
            style: NuitTexte.texte,
            decoration: const InputDecoration(counterText: ''),
          ),
        ),
      );
}

/// Un bouton posé sur la page, hors d'une bulle.
class NuitBoutonPage extends StatelessWidget {
  const NuitBoutonPage(
    this.texte, {
    required this.onTap,
    this.dehors = const EdgeInsets.fromLTRB(10, 6, 10, 10),
    super.key,
  });

  final String texte;
  final VoidCallback? onTap;
  final EdgeInsets dehors;

  @override
  Widget build(BuildContext context) => Padding(
        padding: dehors,
        child: Semantics(
          container: true,
          button: true,
          enabled: onTap != null,
          child: Opacity(
            opacity: onTap == null ? .42 : 1,
            child: NuitAppui(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: NuitTeinte.ardoise.fond,
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
                child: Text(
                  texte,
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte,
                ),
              ),
            ),
          ),
        ),
      );
}

/// Une ligne d'une liste, à l'intérieur d'une feuille.
class NuitChoixListe<T> {
  const NuitChoixListe(this.valeur, this.nom, [this.dit]);

  final T valeur;
  final String nom;
  final String? dit;
}

/// Choisir dans une liste qu'on filtre en écrivant. [ajoute] : ce qui n'y est
/// pas s'ajoute d'un geste ; il rend la valeur à choisir, ou rien.
Future<T?> nuitListe<T>(
  BuildContext context, {
  required String titre,
  required List<NuitChoixListe<T>> choix,
  Future<T?> Function(BuildContext context, String saisi)? ajoute,
  String vide = 'Aucun résultat.',
}) =>
    nuitFeuilleLibre<T>(
      context,
      contenu: (_) => _Liste<T>(
        titre: titre,
        choix: choix,
        ajoute: ajoute,
        vide: vide,
      ),
    );

class _Liste<T> extends StatefulWidget {
  const _Liste({
    required this.titre,
    required this.choix,
    required this.ajoute,
    required this.vide,
  });

  final String titre;
  final List<NuitChoixListe<T>> choix;
  final Future<T?> Function(BuildContext context, String saisi)? ajoute;
  final String vide;

  @override
  State<_Liste<T>> createState() => _ListeState<T>();
}

class _ListeState<T> extends State<_Liste<T>> {
  final _recherche = TextEditingController();
  bool _occupe = false;

  @override
  void initState() {
    super.initState();
    _recherche.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _ajoute(String saisi) async {
    setState(() => _occupe = true);
    try {
      final v = await widget.ajoute!(context, saisi);
      if (v != null && mounted) Navigator.pop(context, v);
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saisi = _recherche.text.trim();
    final vus = [
      for (final c in widget.choix)
        if (nameContains(c.nom, saisi) || nameContains(c.dit ?? '', saisi)) c,
    ];
    final neuf = widget.ajoute != null &&
        saisi.length >= 2 &&
        !widget.choix.any((c) => nameKey(c.nom) == nameKey(saisi));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          namesRoute: true,
          child: Text(widget.titre, style: NuitTexte.grand),
        ),
        const SizedBox(height: 14),
        NuitRecherche(
          champKey: const Key('nuit-liste-recherche'),
          controleur: _recherche,
          exemple:
              widget.ajoute == null ? 'Rechercher' : 'Rechercher ou ajouter',
          dedans: true,
        ),
        const SizedBox(height: 8),
        for (final (i, c) in vus.indexed)
          MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: _occupe ? null : () => Navigator.pop(context, c.valeur),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  // Le trait du haut compte dans la ligne.
                  padding: EdgeInsets.only(top: i == 0 ? 7 : 8, bottom: 7),
                  foregroundDecoration: i == 0
                      ? null
                      : const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: NuitCouleurs.trait),
                          ),
                        ),
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(c.nom, style: NuitTexte.texte),
                      if ((c.dit ?? '').isNotEmpty)
                        Text(c.dit!, style: NuitTexte.petit.enGris),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (vus.isEmpty && !neuf)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(widget.vide, style: NuitTexte.texte.enGris),
          ),
        if (neuf) ...[
          const SizedBox(height: 8),
          NuitBouton.noir(
            'Ajouter «\u00A0$saisi\u00A0»',
            key: const Key('nuit-liste-ajouter'),
            icone: NuitIcones.ajouter,
            occupe: _occupe,
            onTap: () => _ajoute(saisi),
          ),
        ],
        const SizedBox(height: 20),
        NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
      ],
    );
  }
}

/// Une seule réponse, dans une feuille : la toucher la choisit et referme.
/// Rend la ligne choisie ; rien si la personne referme.
Future<(T,)?> nuitUnChoix<T>(
  BuildContext context, {
  required String titre,
  required List<(T, String)> choix,
  required T valeur,
}) =>
    nuitFeuille<(T,)>(
      context,
      titre: titre,
      contenu: (context) => _UnChoix<T>(choix: choix, valeur: valeur),
      bas: (context) =>
          NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
    );

class _UnChoix<T> extends StatefulWidget {
  const _UnChoix({required this.choix, required this.valeur});

  final List<(T, String)> choix;
  final T valeur;

  @override
  State<_UnChoix<T>> createState() => _UnChoixState<T>();
}

class _UnChoixState<T> extends State<_UnChoix<T>> {
  late T _v = widget.valeur;
  bool _pris = false;

  Future<void> _choisis(T v) async {
    if (_pris) return;
    setState(() {
      _v = v;
      _pris = true;
    });
    // Le temps de voir la coche.
    await Future<void>.delayed(
      NuitMouvement.dureeDe(context, const Duration(milliseconds: 220)),
    );
    if (mounted) Navigator.pop(context, (v,));
  }

  @override
  Widget build(BuildContext context) => NuitChoixFeuille(mini: 52, [
        for (final (v, nom) in widget.choix)
          NuitCoche(
            texte: nom,
            valeur: v == _v,
            ronde: true,
            gauche: true,
            onChange: (_) => _choisis(v),
          ),
      ]);
}

/// L'heure : deux roues que le doigt fait tourner, de cinq en cinq minutes.
/// Rend (heure, minute).
Future<(int, int)?> nuitRoue(
  BuildContext context, {
  required String titre,
  required DateTime valeur,
}) =>
    nuitFeuilleLibre<(int, int)>(
      context,
      contenu: (_) => _Roue(titre: titre, valeur: valeur),
    );

class _Roue extends StatefulWidget {
  const _Roue({required this.titre, required this.valeur});

  final String titre;
  final DateTime valeur;

  @override
  State<_Roue> createState() => _RoueState();
}

class _RoueState extends State<_Roue> {
  /// De cinq en cinq, plus la minute déjà enregistrée si elle est entre deux :
  /// ouvrir la roue ne doit pas la changer.
  late final List<int> _minutes = ({
    for (var m = 0; m < 60; m += 5) m,
    widget.valeur.minute,
  }.toList()
    ..sort());
  late int _h = widget.valeur.hour;
  late int _m = _minutes.indexOf(widget.valeur.minute);
  late final _ch = FixedExtentScrollController(initialItem: _h);
  late final _cm = FixedExtentScrollController(initialItem: _m);

  @override
  void dispose() {
    _ch.dispose();
    _cm.dispose();
    super.dispose();
  }

  Widget _colonne(
    String nom,
    FixedExtentScrollController c,
    int n,
    int ou,
    String Function(int) mot,
    ValueChanged<int> change,
  ) {
    void va(int i) => c.animateToItem(
          i,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
    return Semantics(
      container: true,
      label: nom,
      value: mot(ou),
      increasedValue: ou < n - 1 ? mot(ou + 1) : null,
      decreasedValue: ou > 0 ? mot(ou - 1) : null,
      onIncrease: ou < n - 1 ? () => va(ou + 1) : null,
      onDecrease: ou > 0 ? () => va(ou - 1) : null,
      excludeSemantics: true,
      child: SizedBox(
        width: 90,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black,
              Colors.black,
              Colors.transparent,
            ],
            stops: [0, .42, .58, 1],
          ).createShader(r),
          child: ListWheelScrollView(
            controller: c,
            itemExtent: 46,
            diameterRatio: 100,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: change,
            children: [
              for (var i = 0; i < n; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => va(i),
                  child: Center(
                    child: Text(
                      mot(i),
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.4),
                      style: NuitTexte.grand.copyWith(
                        fontWeight: NuitTexte.texte.fontWeight,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String deux(int v) => v.toString().padLeft(2, '0');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          namesRoute: true,
          child: Text(widget.titre, style: NuitTexte.grand),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 230,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 46,
                decoration: BoxDecoration(
                  color: NuitCouleurs.sol,
                  borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _colonne('Heures', _ch, 24, _h, deux, (i) {
                    setState(() => _h = i);
                  }),
                  SizedBox(
                    width: 26,
                    child: ExcludeSemantics(
                      child: Text(
                        'h',
                        textAlign: TextAlign.center,
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.4),
                        style: NuitTexte.grand,
                      ),
                    ),
                  ),
                  _colonne(
                    'Minutes',
                    _cm,
                    _minutes.length,
                    _m,
                    (i) => deux(_minutes[i]),
                    (i) => setState(() => _m = i),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        NuitDuo(
          NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
          NuitBouton.rouge(
            'Choisir ${deux(_h)}h${deux(_minutes[_m])}',
            onTap: () => Navigator.pop(context, (_h, _minutes[_m])),
          ),
        ),
      ],
    );
  }
}
