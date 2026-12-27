import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/support_contact.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contrat du club (preuve d'acceptation, nouvelle version à accepter),
/// export des données et demande d'arrêt ou de suppression du club.
enum ClubContractPart { tout, contrat, donnees }

class ClubContractSection extends ConsumerStatefulWidget {
  const ClubContractSection({this.partie = ClubContractPart.tout, super.key});

  /// Nouveau design : le contrat et les données du club sont deux bulles.
  final ClubContractPart partie;

  @override
  ConsumerState<ClubContractSection> createState() =>
      _ClubContractSectionState();
}

class _ClubContractSectionState extends ConsumerState<ClubContractSection> {
  bool _busy = false;
  bool _agreed = false;
  bool _oubli = false;

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(clubContractRepositoryProvider)
          .accept(clubContractVersion);
      ref.invalidate(clubContractProvider);
      if (mounted) {
        setState(() => _agreed = false);
        _message('Acceptation enregistrée.');
      }
    } catch (_) {
      if (mounted) _message('L’acceptation n’a pas pu être enregistrée.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final json =
          await ref.read(clubContractRepositoryProvider).exportClubData();
      const name = 'donnees-du-club.json';
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(json)),
            mimeType: 'application/json',
            name: name,
          ),
        ],
        fileNameOverrides: [name],
      );
    } catch (_) {
      if (mounted) _message('Les données du club n’ont pas pu être préparées.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _version(String v) {
    final jour = DateTime.tryParse(v);
    return jour == null
        ? legalVersionDate(v)
        : nuitJourEnMots(jour, annee: true);
  }

  Widget _nuitContrat(AsyncValue<ClubContract> contrat) {
    final lire = NuitLignes([
      NuitLigne(
        nom: 'Lire les conditions d’abonnement',
        onTap: () => context.push('/legal/cgv'),
      ),
      NuitLigne(
        nom: 'Lire l’accord sur les données',
        onTap: () => context.push('/legal/donnees-club'),
      ),
    ]);
    return contrat.when(
      skipLoadingOnRefresh: true,
      loading: () => const SizedBox.shrink(),
      error: (_, __) => NuitBulle(
        titre: 'Contrat',
        interieur: NuitBulle.dans,
        child: Text(
          'Contrat indisponible pour le moment.',
          style: NuitTexte.texte.enGris,
        ),
      ),
      data: (value) {
        final version = value.acceptedVersion;
        final accepte = version == clubContractVersion;
        // Un seul bouton rouge par écran : payer passe avant.
        final aPayer =
            switch (ref.watch(clubSubscriptionProvider).valueOrNull) {
          null => false,
          final a => a.state == ClubSubscriptionState.active
              ? a.renewalDueBy(ServerClock.now())
              : a.state != ClubSubscriptionState.canceled,
        };
        void accepter() {
          if (_agreed) {
            _accept();
          } else {
            setState(() => _oubli = true);
          }
        }

        return NuitBulle(
          titre: accepte ? 'Contrat' : 'Contrat à accepter',
          teinte: accepte ? NuitTeinte.ardoise : NuitTeinte.or,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: NuitBulle.dans,
                child: Text(
                  accepte
                      ? 'Version du ${_version(version!)} acceptée pour le '
                          'club.'
                      : version == null
                          ? 'Personne n’a encore accepté les conditions '
                              'd’abonnement pour ce club.'
                          : 'Les conditions ont changé depuis ton '
                              'acceptation, version du ${_version(version)}.',
                  key: Key(
                    accepte
                        ? 'club-contract-accepted'
                        : 'club-contract-to-accept',
                  ),
                  style: NuitTexte.texte.enGris,
                ),
              ),
              lire,
              if (!accepte)
                Padding(
                  padding: NuitBulle.dans,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      NuitCoche(
                        key: const Key('club-contract-agree'),
                        gauche: true,
                        texte: 'J’agis au nom du club et j’accepte pour lui '
                            'les conditions d’abonnement et l’accord sur les '
                            'données.',
                        valeur: _agreed,
                        onChange: _busy
                            ? null
                            : (v) => setState(() {
                                  _agreed = v;
                                  _oubli = false;
                                }),
                      ),
                      if (_oubli)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Coche la case pour accepter.',
                            style: NuitTexte.petit
                                .copyWith(color: NuitCouleurs.non),
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (aPayer)
                        NuitBouton.noir(
                          'Accepter',
                          key: const Key('club-contract-accept'),
                          occupe: _busy,
                          onTap: accepter,
                        )
                      else
                        NuitBouton.rouge(
                          'Accepter',
                          key: const Key('club-contract-accept'),
                          occupe: _busy,
                          onTap: accepter,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _nuitDonnees() => NuitBulle(
        titre: 'Données du club',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitLigne(
              key: const Key('club-export-data'),
              icone: NuitIcones.telecharger,
              nom: 'Télécharger les données du club',
              chevron: false,
              occupe: _busy,
              onTap: _export,
            ),
            Padding(
              padding: NuitBulle.dans,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'L’abonnement ne se renouvelle pas tout seul. Pour '
                    'l’arrêter, il suffit de ne pas repayer.',
                    style: NuitTexte.texte.enGris,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Pour supprimer le club et toutes ses données, '
                    'écris-nous. Nous répondons sous un mois.',
                    style: NuitTexte.texte.enGris,
                  ),
                  const SizedBox(height: 12),
                  NuitBouton.noir(
                    'Demander la suppression du club',
                    key: const Key('club-deletion-request'),
                    onTap: () => launchUrl(
                      SupportContact.mailtoUri(
                        'Suppression du club et de ses données',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif && widget.partie == ClubContractPart.donnees) {
      return _nuitDonnees();
    }
    final contract = ref.watch(clubContractProvider);
    if (NouveauDesign.actif) return _nuitContrat(contract);
    final upToDate =
        contract.valueOrNull?.acceptedVersion == clubContractVersion;
    return PfBubble(
      surface: CalendarCardPalette.matchSurface('championnat'),
      border: CalendarCardPalette.matchBorder('championnat'),
      title: 'CONTRAT ET DONNÉES',
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          contract.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) =>
                const Text('Contrat indisponible pour le moment.'),
            data: (value) {
              if (upToDate) {
                return Text(
                  'Conditions d’abonnement et accord sur les données : '
                  'version du ${legalVersionDate(value.acceptedVersion!)} '
                  'acceptée.',
                  key: const Key('club-contract-accepted'),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value.acceptedVersion == null
                        ? 'Aucune acceptation des conditions d’abonnement n’est '
                            'enregistrée pour ce club.'
                        : 'Les conditions d’abonnement ont changé depuis ton '
                            'acceptation (version du '
                            '${legalVersionDate(value.acceptedVersion!)}).',
                    key: const Key('club-contract-to-accept'),
                  ),
                  CheckboxListTile(
                    key: const Key('club-contract-agree'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _agreed,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _agreed = value ?? false),
                    title: const Text(
                      'J’agis au nom du club et j’accepte pour lui les '
                      'conditions d’abonnement et l’accord sur les données.',
                    ),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: () => context.push('/legal/cgv'),
                        child: const Text('Lire les conditions'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/legal/donnees-club'),
                        child: const Text('Lire l’accord'),
                      ),
                    ],
                  ),
                  FilledButton(
                    key: const Key('club-contract-accept'),
                    onPressed: _busy || !_agreed ? null : _accept,
                    child: const Text('Accepter'),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('club-export-data'),
            onPressed: _busy ? null : _export,
            child: const Text('Télécharger les données du club'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Arrêter l’abonnement ou supprimer le club : l’abonnement est '
            'annuel et ne se renouvelle pas tout seul, il suffit de ne pas '
            'payer le renouvellement. Pour supprimer le club et toutes ses '
            'données, écris-nous : nous répondons sous un mois.',
          ),
          const SizedBox(height: 4),
          TextButton(
            key: const Key('club-deletion-request'),
            onPressed: () => launchUrl(
              SupportContact.mailtoUri('Suppression du club et de ses données'),
            ),
            child: const Text('Demander la suppression du club'),
          ),
        ],
      ),
    );
  }
}
