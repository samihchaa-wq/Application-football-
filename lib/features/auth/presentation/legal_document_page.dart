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
}
