import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/avatar_vivant.dart';
import 'package:petit_filet/features/avatar/presentation/avatar_vivant_etat.dart';
import 'package:petit_filet/features/avatar/presentation/choix_avatar.dart';

/// Ce qu'on règle ensemble : son nom, d'où on regarde l'avatar pendant ce
/// temps, et ce qu'on peut y changer.
enum _Rubrique {
  corps('Corps', VueAvatar.corps, [
    TraitAvatar.taille,
    TraitAvatar.corpulence,
    TraitAvatar.epaules,
  ]),
  peau('Peau', VueAvatar.face, [TraitAvatar.peau]),
  forme('Forme', VueAvatar.face, [TraitAvatar.visage]),
  yeux('Yeux', VueAvatar.yeux, [
    TraitAvatar.yeux,
    TraitAvatar.iris,
    TraitAvatar.ecart,
    TraitAvatar.cils,
  ]),
  sourcils('Sourcils', VueAvatar.sourcils, [TraitAvatar.sourcils]),
  nez('Nez', VueAvatar.nez, [TraitAvatar.nez]),
  bouche('Bouche', VueAvatar.bouche, [TraitAvatar.bouche, TraitAvatar.levres]),
  oreilles('Oreilles', VueAvatar.oreilles, [TraitAvatar.oreilles]),
  marques('Marques', VueAvatar.face, [TraitAvatar.marques]),
  coupe('Coupe', VueAvatar.cheveux, [TraitAvatar.coupe]),
  cheveux('Couleur', VueAvatar.cheveux, [TraitAvatar.cheveux]),
  cotes('Côtés', VueAvatar.cheveux, [TraitAvatar.cotes]),
  bandeau('Bandeau', VueAvatar.cheveux, [TraitAvatar.bandeau]),
  barbe('Forme', VueAvatar.barbe, [TraitAvatar.barbe]),
  barbeCouleur('Couleur', VueAvatar.barbe, [TraitAvatar.barbeCouleur]),
  lunettes('Forme', VueAvatar.lunettes, [TraitAvatar.lunettes]),
  monture('Couleur', VueAvatar.lunettes, [TraitAvatar.monture]);

  const _Rubrique(this.nom, this.vue, this.traits);

  final String nom;
  final VueAvatar vue;
  final List<TraitAvatar> traits;

  /// Rien à régler sur une barbe ou des lunettes qu'on n'a pas, ni sur les
  /// côtés d'une coupe qui garde les siens.
  bool sert(Avatar a) => switch (this) {
        cotes => a.cotesAuChoix,
        barbeCouleur => a[TraitAvatar.barbe] > 0,
        monture => a[TraitAvatar.lunettes] > 0,
        _ => true,
      };
}

enum _Partie {
  corps('Corps', [_Rubrique.corps]),
  visage('Visage', [
    _Rubrique.peau,
    _Rubrique.forme,
    _Rubrique.yeux,
    _Rubrique.sourcils,
    _Rubrique.nez,
    _Rubrique.bouche,
    _Rubrique.oreilles,
    _Rubrique.marques,
  ]),
  cheveux('Cheveux', [
    _Rubrique.coupe,
    _Rubrique.cheveux,
    _Rubrique.cotes,
    _Rubrique.bandeau,
  ]),
  barbe('Barbe', [_Rubrique.barbe, _Rubrique.barbeCouleur]),
  lunettes('Lunettes', [_Rubrique.lunettes, _Rubrique.monture]);

  const _Partie(this.nom, this.rubriques);

  final String nom;
  final List<_Rubrique> rubriques;
}

/// Pour le corps, il jongle sur l'herbe ; pour le reste, on le voit de près.
/// Rien n'est gardé tant qu'on n'a pas enregistré.
class MonAvatarPage extends ConsumerStatefulWidget {
  const MonAvatarPage({
    required this.depart,
    required this.gardien,
    super.key,
  });

  final Avatar depart;
  final bool gardien;

  @override
  ConsumerState<MonAvatarPage> createState() => _MonAvatarPageState();
}

class _MonAvatarPageState extends ConsumerState<MonAvatarPage> {
  late Avatar _choisi = widget.depart;
  _Partie _partie = _Partie.corps;

  /// La rubrique ouverte dans chaque partie.
  final _ouvertes = <_Partie, _Rubrique>{};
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
    // Pas assez de place pour garder l'avatar en vue : il défile avec le reste.
    final defile =
        hauteur < 540 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 3);
    final rubriques = [
      for (final r in _partie.rubriques)
        if (r.sert(_choisi)) r,
    ];
    final gardee = _ouvertes[_partie];
    final rubrique = rubriques.contains(gardee) ? gardee! : rubriques.first;
    final apercu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          image: true,
          label: rubrique.vue == VueAvatar.corps
              ? 'Ton avatar en pied, il jongle'
              : 'Ton avatar',
          child: Container(
            height: (hauteur * .36).clamp(200, 340),
            margin: const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
            decoration: BoxDecoration(
              color: NuitTeinte.ardoise.fond,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
            ),
            clipBehavior: Clip.antiAlias,
            child: AvatarVivant(
              avatar: _choisi,
              vue: rubrique.vue,
              niveau: ref.watch(monNiveauProvider).valueOrNull ?? 0,
              gardien: widget.gardien,
            ),
          ),
        ),
        const SizedBox(height: NuitMesures.espace),
        NuitOnglets<_Partie>(
          nom: 'Ce que tu changes',
          valeur: _partie,
          onChange: (p) => setState(() => _partie = p),
          choix: [for (final p in _Partie.values) (p, p.nom)],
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
          // Pas plus de quatre mots par rangée : ils restent lisibles.
          if (rubriques.length > 1)
            for (var i = 0; i < rubriques.length; i += 4)
              _rangee(rubriques.skip(i).take(4), rubrique),
          for (final t in rubrique.traits)
            ChoixAvatar(
              key: ValueKey(t),
              trait: t,
              avatar: _choisi,
              titre: rubrique.traits.length > 1,
              onChange: _occupe ? null : (a) => setState(() => _choisi = a),
            ),
        ],
        bas: NuitBouton.rouge(
          'Enregistrer mon avatar',
          occupe: _occupe,
          onTap: _change ? _garde : null,
        ),
      ),
    );
  }

  Widget _rangee(Iterable<_Rubrique> choix, _Rubrique ouverte) =>
      NuitOnglets<_Rubrique>(
        nom: _partie.nom,
        hauteur: 44,
        valeur: ouverte,
        choix: [for (final r in choix) (r, r.nom)],
        onChange: (r) => setState(() => _ouvertes[_partie] = r),
      );
}
