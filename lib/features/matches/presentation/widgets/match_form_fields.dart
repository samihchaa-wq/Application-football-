import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/venue_picker_sheet.dart';

/// Éléments communs aux écrans « Ajouter » et « Modifier » d'un match ou
/// d'un événement. Un réglage fait ici se voit sur les deux écrans : ils ne
/// peuvent plus diverger.

/// Libellé d'un groupe de choix (Type, Lieu, Maillot).
class MatchFormLabel extends StatelessWidget {
  const MatchFormLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.w400),
    );
  }
}

/// Bouton de choix (Championnat / Amical, Domicile / Extérieur…).
class MatchChoiceButton extends StatelessWidget {
  const MatchChoiceButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: WidgetStateProperty.all(const Size.fromHeight(48)),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      textStyle: WidgetStateProperty.all(
        const TextStyle(fontWeight: FontWeight.w400),
      ),
    );
    final child = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: _button(style, child),
      ),
    );
  }

  Widget _button(ButtonStyle style, Widget child) {
    if (selected) {
      // Texte blanc par défaut : l'orange sur fond rouge était illisible.
      return FilledButton(
        style: style.copyWith(
          // Fond uni arrondi : le dégradé du thème ignorait les coins ronds.
          backgroundBuilder: (context, states, child) => child!,
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
          ),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
        ),
        onPressed: enabled ? onPressed : null,
        child: child,
      );
    }
    return OutlinedButton(
      style: style,
      onPressed: enabled ? onPressed : null,
      child: child,
    );
  }
}

/// Bouton « + » carré, seul sur sa part de la ligne Adversaire.
class MatchAddOpponentButton extends StatelessWidget {
  const MatchAddOpponentButton({required this.onPressed, super.key});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ajouter un adversaire',
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          padding: EdgeInsets.zero,
        ),
        onPressed: onPressed,
        child: const Icon(
          Icons.add_outlined,
          semanticLabel: 'Ajouter un adversaire',
        ),
      ),
    );
  }
}

/// Journée de championnat : libellé et petit champ sur la même ligne.
class MatchChampionshipRoundField extends StatelessWidget {
  const MatchChampionshipRoundField({
    required this.controller,
    required this.enabled,
    required this.round,
    required this.roundsOfSeason,
    this.emptyHelper,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;

  /// Journée actuellement saisie (`null` si le champ est vide).
  final int? round;
  final List<int?> roundsOfSeason;

  /// Phrase affichée quand le champ est vide.
  final String? emptyHelper;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = round;
    final helper = current != null &&
            championshipRoundIsAlreadyUsed(
              round: current,
              roundsOfSeason: roundsOfSeason,
            )
        ? 'Déjà utilisée cette saison'
        : (current == null ? emptyHelper : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MatchCompactNumberRow(
          label: 'Journée de championnat :',
          controller: controller,
          enabled: enabled,
          onChanged: (value) => onChanged(int.tryParse(value.trim())),
          validator: (value) {
            final text = (value ?? '').trim();
            if (text.isEmpty) return null;
            final n = int.tryParse(text);
            if (n == null || n < 1 || n > maxChampionshipRound) {
              return '1 à $maxChampionshipRound';
            }
            return null;
          },
        ),
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(helper, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// Une ligne « libellé + petit champ encadré » : le champ ne prend que la
/// place d'un nombre, le pavé numérique seul s'ouvre au toucher.
class MatchCompactNumberRow extends StatelessWidget {
  const MatchCompactNumberRow({
    required this.label,
    required this.controller,
    required this.enabled,
    required this.validator,
    this.onChanged,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final bool enabled;
  final String? Function(String?) validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 64,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            maxLength: 2,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: onChanged,
            decoration: InputDecoration(
              counterText: '',
              isDense: true,
              semanticCounterText: label,
            ),
            validator: validator,
          ),
        ),
      ],
    );
  }
}

/// Nombre de joueurs convoqués : le libellé, puis un petit champ encadré sur
/// la même ligne (pavé numérique seul au toucher).
class MatchSquadSizeField extends StatelessWidget {
  const MatchSquadSizeField({
    required this.controller,
    required this.enabled,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return MatchCompactNumberRow(
      label: 'Nombre de joueurs convoqués :',
      controller: controller,
      enabled: enabled,
      validator: (value) {
        final n = int.tryParse((value ?? '').trim());
        if (n == null || n < 1 || n > 30) return '1 à 30';
        return null;
      },
    );
  }
}

/// Adresse du match : champ sans icône, bouton « Autre stade » et, pour un
/// match avec adversaire, la case « Garder… » sur une ligne. À domicile, elle
/// change le terrain du club ; à l'extérieur, celui de l'adversaire.
class MatchAddressFields extends StatelessWidget {
  const MatchAddressFields({
    required this.controller,
    required this.enabled,
    required this.onEdited,
    required this.onPickVenue,
    required this.showRemember,
    required this.isHome,
    required this.remember,
    required this.onRememberChanged,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onEdited;
  final VoidCallback onPickVenue;
  final bool showRemember;
  final bool isHome;
  final bool remember;
  final ValueChanged<bool>? onRememberChanged;

  Widget _nuit() => NuitBulle(
        titre: 'Lieu',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: NuitBulle.dans,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NuitAdresse(
                    nom: 'Adresse, facultatif',
                    controleur: controller,
                    actif: enabled,
                    surChange: (_) => onEdited(),
                  ),
                  const SizedBox(height: 10),
                  NuitBouton.noir(
                    'Autre stade',
                    key: const Key('match-form-other-venue'),
                    icone: NuitIcones.stade,
                    onTap: enabled ? onPickVenue : null,
                  ),
                ],
              ),
            ),
            if (showRemember)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: NuitInterrupteur(
                  marge: NuitMesures.marge,
                  texte: isHome
                      ? 'Garder pour nos matchs à domicile'
                      : 'Garder cette adresse pour cette équipe',
                  valeur: remember,
                  onChange: enabled ? onRememberChanged : null,
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: controller,
          enabled: enabled,
          onChanged: (_) => onEdited(),
          textCapitalization: TextCapitalization.words,
          keyboardType: TextInputType.multiline,
          minLines: 1,
          maxLines: 3,
          maxLength: 300,
          buildCounter: (context,
                  {required currentLength, required isFocused, maxLength}) =>
              null,
          decoration: const InputDecoration(
            labelText: 'Adresse (facultatif)',
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('match-form-other-venue'),
            onPressed: enabled ? onPickVenue : null,
            child: const Text('Autre stade'),
          ),
        ),
        if (showRemember)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: remember,
            onChanged: enabled && onRememberChanged != null
                ? (value) => onRememberChanged!(value ?? false)
                : null,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                isHome
                    ? 'Garder pour nos matchs à domicile'
                    : 'Garder cette adresse pour cette équipe',
                maxLines: 1,
                softWrap: false,
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
      ],
    );
  }
}

/// Ouvre la liste des stades connus du club ; renvoie le stade choisi.
Future<ClubVenue?> pickClubVenue({
  required BuildContext context,
  required WidgetRef ref,
  required bool canAdd,
}) async {
  final repository = ref.read(matchesRepositoryProvider);
  final venues = await repository.fetchClubVenues();
  if (!context.mounted) return null;
  return showVenuePickerSheet(
    context: context,
    venues: venues,
    onAdd: canAdd
        ? (name, address) =>
            repository.addClubVenue(name: name, address: address)
        : null,
  );
}
