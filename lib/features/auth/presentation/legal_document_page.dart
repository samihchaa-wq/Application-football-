import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/legal/data/offer_terms_provider.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';
import 'package:go_router/go_router.dart';

/// Mentions légales, CGU ou politique de confidentialité. Accessible sans
/// être connecté : on doit pouvoir les lire avant de créer un compte.
class LegalDocumentPage extends ConsumerWidget {
  const LegalDocumentPage({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terms =
        ref.watch(offerTermsProvider).valueOrNull ?? const OfferTerms();
    final document = legalDocumentBySlug(slug);
    if (NouveauDesign.actif) return _nuit(context, document, terms);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/auth/sign-in');
            }
          },
        ),
        // Entier même sur un petit téléphone : « Accord sur le traitement des
        // données des membres » se terminait par « … ».
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(document?.title ?? 'Document introuvable'),
        ),
      ),
      body: document == null
          ? const Center(child: Text('Ce document n’existe pas.'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    for (final section in document.sections) ...[
                      Text(section.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final paragraph in section.paragraphs) ...[
                        SelectableText(terms.apply(paragraph)),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Version du ${legalVersionDate(legalVersionOf(document))}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final other in legalDocuments)
                          if (other.slug != document.slug)
                            TextButton(
                              // Ouvert depuis l'inscription : `go` fermait
                              // le formulaire, tout était à ressaisir.
                              onPressed: () => context.canPop()
                                  ? context
                                      .pushReplacement('/legal/${other.slug}')
                                  : context.go('/legal/${other.slug}'),
                              child: Text(other.title),
                            ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _nuit(
      BuildContext context, LegalDocument? document, OfferTerms offre) {
    void revient() =>
        context.canPop() ? context.pop() : context.go('/auth/sign-in');
    if (document == null) {
      return NuitPage(
        titre: 'Document introuvable',
        surRetour: revient,
        centre: true,
        enfants: [
          NuitSeule(
            icone: NuitIcones.document,
            ton: NuitTon.phrase,
            titre: 'Ce document n’existe pas.',
            bouton: NuitBouton.noir('Revenir', onTap: revient),
          ),
        ],
      );
    }
    return NuitPage(
      // Une page par texte : passer de l'un à l'autre repart du haut.
      key: ValueKey(document.slug),
      titre: document.title,
      surRetour: revient,
      enfants: [
        for (final section in document.sections)
          NuitBulle(
            titre: section.title,
            interieur: NuitBulle.dans,
            // On peut le copier.
            child: SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, texte) in section.paragraphs.indexed) ...[
                    if (i > 0)
                      SizedBox(height: texte.startsWith('• ') ? 8 : 10),
                    _Paragraphe(sansCoupe(offre.apply(texte))),
                  ],
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 14),
          child: Text(
            'Version du ${nuitJourEnMots(DateTime.parse(legalVersionOf(document)), annee: true)}',
            style: NuitTexte.petit.enGris,
          ),
        ),
        NuitBulle(
          titre: 'Les autres textes',
          child: NuitLignes([
            for (final autre in legalDocuments)
              if (autre.slug != document.slug)
                NuitLigne(
                  nom: autre.title,
                  onTap: () => context.canPop()
                      ? context.pushReplacement('/legal/${autre.slug}')
                      : context.go('/legal/${autre.slug}'),
                ),
          ]),
        ),
      ],
    );
  }
}

/// « • » en fait un point d'une liste.
class _Paragraphe extends StatelessWidget {
  const _Paragraphe(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    final style = NuitTexte.texte.copyWith(height: 24 / 18);
    if (!texte.startsWith('• ')) return Text(texte, style: style);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 18, child: Text('•', style: style.enGris)),
        Expanded(child: Text(texte.substring(2), style: style)),
      ],
    );
  }
}
