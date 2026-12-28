import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart'
    show formatEuros;
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/billing/presentation/invoice_download.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'platform_invoices_nuit.dart';

/// Factures dans la console de l'éditeur : coordonnées imprimées, factures en
/// attente à émettre, liste complète et export du livre des recettes.
class PlatformInvoicesSection extends ConsumerWidget {
  const PlatformInvoicesSection({
    super.key,
    this.save = shareFile,
    this.showSeller = true,
  });

  final FileSaver save;

  /// Les coordonnées de l'éditeur sont dans Réglages ; la Caisse les masque.
  final bool showSeller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _FacturesNuit(save: save);
  }
}

/// Prend le conteneur, à lire avant l'attente : la page a pu être retirée
/// pendant l'enregistrement.
void _refresh(ProviderContainer container) {
  container.invalidate(platformInvoicesProvider);
  container.invalidate(platformInvoiceSettingsProvider);
}

/// Coordonnées de l'éditeur imprimées sur les factures (dont le SIRET).
class PlatformSellerCard extends ConsumerWidget {
  const PlatformSellerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformInvoiceSettingsProvider);
    final value = settings.valueOrNull;
    return _nuit(context, ref, settings);
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    InvoiceSettings value,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final saved = await nuitFenetre<bool>(
      context,
      (_) => _SellerDialog(
        initial: value,
        repository: ref.read(invoiceRepositoryProvider),
      ),
    );
    if (saved == true) _refresh(container);
  }
}

class _InvoiceList extends ConsumerWidget {
  const _InvoiceList({required this.invoices, required this.save});

  final List<Invoice> invoices;
  final FileSaver save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = invoices.where((invoice) => !invoice.isIssued).toList();
    final issued = invoices.where((invoice) => invoice.isIssued).toList();
    final issuable = pending.any((invoice) => invoice.blocker == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending.isNotEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'En attente (${pending.length})',
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      'Sans numéro tant qu’elles ne sont pas émises. Écarte '
                      'celles qui ne correspondent pas à un vrai paiement '
                      '(club de démonstration, test).',
                    ),
                  ),
                  for (final invoice in pending)
                    _PendingTile(invoice: invoice, save: save),
                  if (issuable)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          key: const Key('platform-invoices-issue'),
                          onPressed: () => _issue(context),
                          child: const Text('Émettre les factures prêtes'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (pending.isNotEmpty) const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text('Factures émises (${issued.length})',
                          style: const TextStyle(fontSize: 18)),
                      OutlinedButton(
                        key: const Key('platform-invoices-export'),
                        onPressed: issued.isEmpty
                            ? null
                            : () => _export(context, ref, issued),
                        child: const Text('Livre des recettes (tableur)'),
                      ),
                    ],
                  ),
                ),
                if (issued.isEmpty)
                  const ListTile(title: Text('Aucune facture émise.'))
                else
                  for (final invoice in issued)
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: Text(
                        '${invoice.number} · '
                        '${formatInvoiceAmount(invoice.amountCents)}',
                      ),
                      subtitle: Text(
                        '${invoice.buyerName ?? ''} · émise le '
                        '${formatInvoiceDay(invoice.issuedOn)}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Télécharger la facture',
                        icon: const Icon(Icons.download_outlined),
                        onPressed: () => _pdf(context, invoice, save),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _issue(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final pretes =
        invoices.where((i) => !i.isIssued && i.blocker == null).length;
    // L'émission attribue des numéros définitifs : on demande confirmation.
    final confirmed = await nuitQuestion(
      context,
      titre: pretes == 1
          ? 'Émettre la facture\u00A0?'
          : 'Émettre $pretes factures\u00A0?',
      texte: '${pretes == 1 ? 'Elle reçoit' : 'Chacune reçoit'} un numéro '
          'définitif. C’est sans retour.',
      oui: pretes == 1 ? 'Émettre la facture' : 'Émettre les factures',
    );
    if (!confirmed) return;
    try {
      final count =
          await container.read(invoiceRepositoryProvider).issuePending();
      messenger.showSnackBar(
        SnackBar(
            content: Text(
                '${AppFormats.counted(count, 'facture émise', 'factures émises')}.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Les factures n’ont pas été émises.')),
      );
    }
    _refresh(container);
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    List<Invoice> issued,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final creditNotes = await ref.read(platformCreditNotesProvider.future);
      await downloadReceiptsBook(issued, creditNotes, save: save);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('L’export n’a pas pu être préparé.')),
      );
    }
  }
}

Future<void> _pdf(BuildContext context, Invoice invoice, FileSaver save) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await downloadInvoicePdf(invoice, save: save);
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('La facture n’a pas pu être préparée.')),
    );
  }
}

class _PendingTile extends ConsumerWidget {
  const _PendingTile({required this.invoice, required this.save});

  final Invoice invoice;
  final FileSaver save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      key: ValueKey('platform-pending-invoice-${invoice.id}'),
      leading: const Icon(Icons.hourglass_empty_outlined),
      title: Text(
        '${invoice.buyerName ?? 'Club'} · '
        '${formatInvoiceAmount(invoice.amountCents)}',
      ),
      subtitle: Text(
        'Payé le ${formatInvoiceDay(invoice.receivedOn)} · '
        '${invoice.blocker?.label ?? 'Prête à émettre'}',
      ),
      trailing: Wrap(
        children: [
          if (invoice.blocker == InvoiceBlocker.buyerAddress &&
              invoice.clubId != null)
            IconButton(
              key: ValueKey('platform-invoice-buyer-${invoice.id}'),
              tooltip: 'Saisir l’adresse du club',
              icon: const Icon(Icons.edit_location_alt_outlined),
              onPressed: () => _buyer(context, ref),
            ),
          IconButton(
            tooltip: 'Aperçu en brouillon',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: () => _pdf(context, invoice, save),
          ),
          IconButton(
            key: ValueKey('platform-invoice-discard-${invoice.id}'),
            tooltip: 'Écarter',
            icon: const Icon(Icons.delete_outlined),
            onPressed: () => _discard(context),
          ),
        ],
      ),
    );
  }

  Future<void> _buyer(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final saved = await nuitFenetre<bool>(
      context,
      (_) => _BuyerDialog(
        invoice: invoice,
        repository: ref.read(invoiceRepositoryProvider),
      ),
    );
    if (saved == true) _refresh(container);
  }

  Future<void> _discard(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await nuitQuestion(
      context,
      titre: 'Écarter cette facture\u00A0?',
      texte: 'Le paiement reste noté, mais aucune facture ne sera émise. À '
          'garder pour les paiements de test.',
      oui: 'Écarter la facture',
    );
    if (confirmed != true) return;
    try {
      await container
          .read(invoiceRepositoryProvider)
          .discardPending(invoice.id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('La facture n’a pas été écartée.')),
      );
    }
    _refresh(container);
  }
}

class _SellerDialog extends StatefulWidget {
  const _SellerDialog({required this.initial, required this.repository});

  final InvoiceSettings initial;
  final InvoiceRepository repository;

  @override
  State<_SellerDialog> createState() => _SellerDialogState();
}

class _SellerDialogState extends State<_SellerDialog> {
  late final _name = TextEditingController(text: widget.initial.sellerName);
  late final _address =
      TextEditingController(text: widget.initial.sellerAddress);
  late final _siret = TextEditingController(text: widget.initial.siret);
  late final _email = TextEditingController(text: widget.initial.contactEmail);
  bool _saving = false;
  String? _error;

  /// [_error] vise un champ, pas le serveur.
  bool _faute = false;

  @override
  void dispose() {
    for (final controller in [_name, _address, _siret, _email]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final siret = _siret.text.replaceAll(RegExp(r'\s'), '');
    if (siret.isNotEmpty && !RegExp(r'^\d{14}$').hasMatch(siret)) {
      setState(() {
        _faute = true;
        _error = 'Le SIRET compte 14 chiffres.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _faute = false;
      _error = null;
    });
    try {
      await widget.repository.saveSettings(
        sellerName: _name.text,
        sellerAddress: _address.text,
        siret: siret,
        contactEmail: _email.text,
      );
      if (mounted) closeWindow(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Les coordonnées n’ont pas été enregistrées. Réessaie.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _BuyerDialog extends StatefulWidget {
  const _BuyerDialog({required this.invoice, required this.repository});

  final Invoice invoice;
  final InvoiceRepository repository;

  @override
  State<_BuyerDialog> createState() => _BuyerDialogState();
}

class _BuyerDialogState extends State<_BuyerDialog> {
  late final _name = TextEditingController(text: widget.invoice.buyerName);
  late final _address =
      TextEditingController(text: widget.invoice.buyerAddress);
  bool _saving = false;
  String? _error;

  /// [_error] vise un champ, pas le serveur.
  bool _faute = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_address.text.trim().length < 5) {
      setState(() {
        _faute = true;
        _error = 'Saisis l’adresse complète du club.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _faute = false;
      _error = null;
    });
    try {
      await widget.repository.setClubBillingDetails(
        clubId: widget.invoice.clubId!,
        name: _name.text,
        address: _address.text,
      );
      if (mounted) closeWindow(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Les coordonnées n’ont pas été enregistrées. Réessaie.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}
