import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/billing/presentation/invoice_download.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Factures et avoirs du club, téléchargeables par ses administrateurs.
class ClubInvoicesList extends ConsumerWidget {
  const ClubInvoicesList({super.key, this.save = shareFile});

  final FileSaver save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoices = ref.watch(clubInvoicesProvider);
    final creditNotes = ref.watch(clubCreditNotesProvider);
    final needsAddress = ref.watch(clubSubscriptionProvider.select(
      (state) => state.valueOrNull?.invoiceNeedsAddress ?? false,
    ));
    return PfBubble(
      key: const Key('club-invoices'),
      surface: CalendarCardPalette.matchSurface('championnat'),
      border: CalendarCardPalette.matchBorder('championnat'),
      title: 'FACTURES',
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (needsAddress) ...[
            const Text(
              'Ton paiement est enregistré. Pour créer la facture, il manque '
              'l’adresse postale du club.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('club-invoice-add-address'),
              // La facture est créée dès que l'adresse est enregistrée ; les
              // réglages relisent alors ces listes.
              onPressed: () => context.push('/admin/club?rubrique=contact'),
              child: const Text('Ajouter l’adresse'),
            ),
            const SizedBox(height: 12),
          ],
          invoices.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const Text(
                'Impossible de charger les factures pour le moment.'),
            data: (list) => list.isEmpty
                ? needsAddress
                    ? const SizedBox.shrink()
                    : const Text(
                        'Aucune facture pour l’instant. Une facture est créée '
                        'à chaque paiement de l’abonnement.',
                      )
                : Column(
                    children: [
                      for (final invoice in list)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${invoice.number} · '
                            '${formatInvoiceAmount(invoice.amountCents)}',
                          ),
                          subtitle: Text(
                            'Du ${formatInvoiceDay(invoice.periodStart)} au '
                            '${formatInvoiceDay(invoice.periodEnd)}',
                          ),
                          trailing: IconButton(
                            key:
                                ValueKey('club-invoice-download-${invoice.id}'),
                            tooltip: 'Télécharger la facture',
                            icon: const Icon(Icons.download_outlined),
                            onPressed: () => _download(
                              context,
                              () => downloadInvoicePdf(invoice, save: save),
                              'La facture n’a pas pu être préparée.',
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          // Remboursement : l'avoir est la pièce qui annule la facture. Le
          // club le trouve ici, sans attendre qu'on le lui envoie.
          creditNotes.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) =>
                const Text('Impossible de charger les avoirs pour le moment.'),
            data: (list) => Column(
              children: [
                for (final note in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Avoir ${note.number} · '
                      '${formatInvoiceAmount(note.amountCents)}',
                    ),
                    subtitle: Text(
                      'Remboursement du ${formatInvoiceDay(note.refundedOn)}, '
                      'facture ${note.invoiceNumber}',
                    ),
                    trailing: IconButton(
                      key: ValueKey('club-credit-note-download-${note.id}'),
                      tooltip: 'Télécharger l’avoir',
                      icon: const Icon(Icons.download_outlined),
                      onPressed: () => _download(
                        context,
                        () => downloadCreditNotePdf(note, save: save),
                        'L’avoir n’a pas pu être préparé.',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _download(
    BuildContext context,
    Future<void> Function() download,
    String failure,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await download();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
  }
}
