import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/jongleur.dart';
import 'package:petit_filet/features/avatar/presentation/visage_avatar.dart';

enum _Partie { corps, visage, peau, coupe, couleur, barbe }

/// Pour la silhouette, il jongle sur la pelouse ; en gros plan pour le visage.
/// Rien n'est gardé tant qu'on n'a pas enregistré.
class MonAvatarPage extends ConsumerStatefulWidget {
  const MonAvatarPage({
    required this.depart,
    required this.gardien,
    this.joueur = 'moi',
    super.key,
  });

  final Avatar depart;
  final bool gardien;

  /// Qui c'est : les mêmes chaussures que sur l'accueil.
  final String joueur;

  @override
  ConsumerState<MonAvatarPage> createState() => _MonAvatarPageState();
}

class _MonAvatarPageState extends ConsumerState<MonAvatarPage> {
  late Avatar _choisi = widget.depart;
  _Partie _partie = _Partie.corps;
  TraitVisage _trait = TraitVisage.yeux;
  bool _occupe = false;

  bool get _change => _choisi != widget.depart;

  Future<void> _quitte() async {
    if (_occupe) return;
    final part = !_change ||
        await nuitQuestion(
          context,
          titre: 'Quitter sans enregistrer ?',
          texte: 'Tes changements seront perdus.',
          oui: 'Quitter',
          non: 'Rester',
        );
    if (part && mounted) Navigator.of(context).pop();
  }

  Future<void> _garde() async {
    setState(() => _occupe = true);
    try {
      await ref.read(avatarRepositoryProvider).garde(_choisi);
      if (!mounted) return;
      ref
        ..invalidate(monAvatarProvider)
        ..invalidate(avatarsDuMatchProvider);
      nuitMot(
          context, 'Avatar enregistré. C’est lui qui jongle sur l’accueil.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _occupe = false);
      nuitMot(context, humanizeError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hauteur = MediaQuery.sizeOf(context).height;
    final defile = hauteur < 540;
    final grand = hauteur < 700 ? 176.0 : 240.0;
    final entier = _partie == _Partie.corps;
    final apercu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          image: true,
          label: entier ? 'Ton avatar en pied, il jongle' : 'Ton avatar',
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: NuitTeinte.ardoise.fond,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
            ),
            clipBehavior: Clip.antiAlias,
            child: entier
                ? Jongleur(
                    id: widget.joueur,
                    avatar: _choisi,
                    niveau: ref.watch(monNiveauProvider).valueOrNull ?? 0,
                    hauteur: grand,
                    gardien: widget.gardien,
                  )
                : VisageAvatar(
                    avatar: _choisi,
                    hauteur: grand,
                    gardien: widget.gardien,
                  ),
          ),
        ),
        const SizedBox(height: NuitMesures.espace),
        NuitOnglets<_Partie>(
          nom: 'Ce que tu changes',
          valeur: _partie,
          onChange: (p) => setState(() => _partie = p),
          choix: const [
            (_Partie.corps, 'Corps'),
            (_Partie.visage, 'Visage'),
            (_Partie.peau, 'Peau'),
            (_Partie.coupe, 'Coupe'),
            (_Partie.couleur, 'Couleur'),
            (_Partie.barbe, 'Barbe'),
          ],
        ),
      ],
    );
    return PopScope(
      canPop: !_change && !_occupe,
      onPopInvokedWithResult: (parti, _) {
        if (!parti) _quitte();
      },
      child: NuitPage(
        titre: 'Mon avatar',
        surRetour: _quitte,
        fixe: defile ? null : apercu,
        enfants: [
          if (defile) apercu,
          if (_partie == _Partie.visage) ...[
            _onglets(TraitVisage.values.take(4)),
            _onglets(TraitVisage.values.skip(4)),
          ],
          _grille(),
        ],
        bas: NuitBouton.rouge(
          'Enregistrer mon avatar',
          occupe: _occupe,
          onTap: _change ? _garde : null,
        ),
      ),
    );
  }

  Widget _onglets(Iterable<TraitVisage> traits) => NuitOnglets<TraitVisage>(
        nom: 'Trait du visage',
        hauteur: 44,
        valeur: _trait,
        choix: [for (final t in traits) (t, t.nom)],
        onChange: (t) => setState(() => _trait = t),
      );

  Widget _reglage(
    String nom,
    List<String> choix,
    int valeur,
    Avatar Function(int) change,
  ) =>
      NuitBulle(
        titre: nom,
        droite: choix[valeur],
        child: Semantics(
          label: nom,
          child: Slider(
            key: ValueKey(nom),
            value: valeur.toDouble(),
            max: choix.length - 1.0,
            divisions: choix.length - 1,
            activeColor: NuitCouleurs.rouge,
            inactiveColor: NuitCouleurs.bord,
            semanticFormatterCallback: (v) => choix[v.round()],
            onChanged: _occupe
                ? null
                : (v) => setState(() => _choisi = change(v.round())),
          ),
        ),
      );

  Widget _grille() {
    final cases = switch (_partie) {
      _Partie.corps => [
          _reglage(
            'Taille',
            Avatar.tailles,
            _choisi.taille,
            (i) => _choisi.copyWith(taille: i),
          ),
          _reglage(
            'Corpulence',
            Avatar.corpulences,
            _choisi.corpulence,
            (i) => _choisi.copyWith(corpulence: i),
          ),
          _reglage(
            'Épaules',
            Avatar.largeurs,
            _choisi.epaules,
            (i) => _choisi.copyWith(epaules: i),
          ),
        ],
      _Partie.visage => [
          for (final (i, c) in _trait.choix.indexed)
            _case(
              c,
              _choisi.copyWith(traits: _choisi.traits.avec(_trait, i)),
              i == _choisi.traits[_trait],
            ),
        ],
      // Pour la peau, sans la barbe : on voit mieux la couleur.
      _Partie.peau => [
          for (final (i, c) in Avatar.peaux.indexed)
            _case(c.$2, _choisi.copyWith(peau: i), i == _choisi.peau,
                montre: _choisi.copyWith(peau: i, barbe: 0), ecrit: false),
        ],
      _Partie.coupe => [
          for (final (i, c) in Avatar.coupes.indexed)
            _case(c.$2, _choisi.copyWith(coupe: i), i == _choisi.coupe),
        ],
      _Partie.couleur => [
          for (final (i, c) in Avatar.teintes.indexed)
            _case(c.$2, _choisi.copyWith(cheveux: i), i == _choisi.cheveux),
        ],
      _Partie.barbe => [
          for (final (i, c) in Avatar.barbes.indexed)
            _case(c, _choisi.copyWith(barbe: i), i == _choisi.barbe),
        ],
    };
    if (_partie == _Partie.corps) return Column(children: cases);
    return LayoutBuilder(
      builder: (context, c) {
        const ecart = 8.0;
        final large = c.maxWidth - 2 * NuitMesures.espace;
        // Une case garde la place de son mot, même en grand texte.
        final mini = 78 * MediaQuery.textScalerOf(context).scale(1);
        final n = ((large + ecart) / (mini + ecart)).floor().clamp(2, 4);
        final l = (large - ecart * (n - 1)) / n;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            NuitMesures.espace,
            0,
            NuitMesures.espace,
            NuitMesures.espace,
          ),
          child: Wrap(
            spacing: ecart,
            runSpacing: ecart,
            children: [
              for (final w in cases) SizedBox(width: l - .01, child: w)
            ],
          ),
        );
      },
    );
  }

  Widget _case(
    String nom,
    Avatar avatar,
    bool choisi, {
    Avatar? montre,
    bool ecrit = true,
  }) =>
      Semantics(
        key: ValueKey('$_partie $nom'),
        container: true,
        button: true,
        selected: choisi,
        label: nom,
        child: NuitAppui(
          rayon: 18,
          onTap: _occupe ? null : () => setState(() => _choisi = avatar),
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.fromLTRB(4, 4, 4, ecrit ? 7 : 4),
              decoration: BoxDecoration(
                color: choisi ? NuitCouleurs.rouge : NuitTeinte.ardoise.fond,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: NuitTeinte.ardoise.fond,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: VisageAvatar(
                      avatar: montre ?? avatar,
                      hauteur: 76,
                      gardien: widget.gardien,
                    ),
                  ),
                  if (ecrit) ...[
                    const SizedBox(height: 4),
                    Text(
                      nom,
                      textAlign: TextAlign.center,
                      style: choisi
                          ? NuitTexte.petit.enDemi.copyWith(color: Colors.white)
                          : NuitTexte.petit,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}
