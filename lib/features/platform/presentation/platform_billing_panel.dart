import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/data/platform_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_billing.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

part 'platform_billing_nuit.dart';

/// Prend le conteneur, à lire avant l'attente : la fiche du club est retirée
/// quand le gestionnaire change de fenêtre (copier la référence d'un
/// virement), la fenêtre de saisie reste ouverte par-dessus.
void _refreshClub(ProviderContainer container, String clubId) {
  container.invalidate(platformBillingProvider(clubId));
  container.invalidate(platformSnapshotProvider);
  container.invalidate(platformAlertsProvider);
}

void _toast(ScaffoldMessengerState messenger, String text) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));
}

// ---------------------------------------------------------------------------
// Abonnement et actions
// ---------------------------------------------------------------------------

class _ActesAbonnement {
  const _ActesAbonnement({required this.team, required this.billing});

  final PlatformTeam team;
  final PlatformBilling billing;

  Future<void> _recordPayment(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final result = await nuitFenetre<RecordedPayment>(
        context,
        (_) => _RecordPaymentDialog(
              team: team,
              defaultAmountCents:
                  billing.amountDueCents ?? billing.basePriceCents ?? 7900,
              repository: ref.read(platformBillingRepositoryProvider),
            ));
    if (result == null) return;
    _refreshClub(container, team.id);
    _toast(
      messenger,
      'Paiement noté. Abonnement payé jusqu’au '
      '${platformDay(result.periodEnd)}.'
      '${result.reopened ? ' Le club a retrouvé l’accès.' : ''}',
    );
  }

  Future<void> _grant(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final result = await nuitFenetre<GrantedPeriod>(
        context,
        (_) => _GrantDialog(
              team: team,
              trial: billing.isTrial,
              repository: ref.read(platformBillingRepositoryProvider),
            ));
    if (result == null) return;
    _refreshClub(container, team.id);
    _toast(
      messenger,
      '${result.trialExtension ? 'Essai prolongé' : 'Période offerte'} '
      'jusqu’au ${platformDay(result.periodEnd)}.'
      '${result.reopened ? ' Le club a retrouvé l’accès.' : ''}',
    );
  }

  Future<void> _terms(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final saved = await nuitFenetre<bool>(
        context,
        (_) => _TermsDialog(
              team: team,
              billing: billing,
              repository: ref.read(platformBillingRepositoryProvider),
            ));
    if (saved != true) return;
    _refreshClub(container, team.id);
    _toast(messenger, 'Tarif et note enregistrés.');
  }

  Future<void> _billingDetails(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final saved = await nuitFenetre<bool>(
        context,
        (_) => _BillingDetailsDialog(
              team: team,
              billing: billing,
              repository: ref.read(platformBillingRepositoryProvider),
            ));
    if (saved != true) return;
    _refreshClub(container, team.id);
    _toast(messenger, 'Adresse de facturation enregistrée.');
  }

  Future<void> _toggleAccess(
    BuildContext context,
    bool suspended,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await nuitQuestion(
      context,
      titre: suspended ? 'Rouvrir l’accès\u00A0?' : 'Suspendre l’accès\u00A0?',
      texte: suspended
          ? 'Les membres de ${team.name} retrouvent l’appli tout de suite.'
          : 'Les membres de ${team.name} ne pourront plus utiliser l’appli. '
              'Leurs données sont gardées. L’accès ne se rouvre que d’ici.',
      oui: suspended ? 'Rouvrir l’accès' : 'Suspendre l’accès',
    );
    if (confirmed != true) return;
    try {
      await container
          .read(platformBillingRepositoryProvider)
          .setClubAccess(clubId: team.id, suspended: !suspended);
      _refreshClub(container, team.id);
      _toast(messenger, suspended ? 'Accès rouvert.' : 'Accès suspendu.');
    } catch (error) {
      _toast(messenger, humanizeError(error));
    }
  }
}

extension on String {
  String? get ifEmpty => isEmpty ? null : this;
}

// ---------------------------------------------------------------------------
// Historique
// ---------------------------------------------------------------------------

class _ActesPaiement {
  const _ActesPaiement({
    required this.team,
  });

  final PlatformTeam team;

  Future<void> _refund(
    BuildContext context,
    WidgetRef ref,
    PlatformPayment payment,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final result = await nuitFenetre<RecordedRefund>(
        context,
        (_) => _RefundDialog(
              team: team,
              payment: payment,
              repository: ref.read(platformBillingRepositoryProvider),
            ));
    if (result == null) return;
    _refreshClub(container, team.id);
    final base = !result.recorded
        ? 'Remboursé par Stripe. Il apparaîtra ici dans quelques instants.'
        : result.creditNoteNumber == null
            ? 'Remboursement noté. L’avoir sera émis avec la facture.'
            : 'Remboursement noté, avoir ${result.creditNoteNumber}.';
    _toast(
      messenger,
      switch (result.accessRemoved) {
        true => '$base Accès du club retiré.',
        false => '$base Mais la suspension du club a échoué : '
            'suspends-le à la main.',
        null => base,
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogues
// ---------------------------------------------------------------------------

/// Base commune : enregistrement, erreur affichée, boutons.
abstract class _ActionDialogState<T extends StatefulWidget> extends State<T> {
  bool saving = false;
  String? error;

  /// Ce que le serveur a répondu ; sinon, [error] vise un champ.
  String? panne;
  String? get faute => error == panne ? null : error;

  void redessine(VoidCallback change) => setState(change);

  Future<void> run(Future<Object?> Function() action) async {
    setState(() {
      saving = true;
      error = panne = null;
    });
    try {
      final result = await action();
      if (mounted) closeWindow(context, result);
    } catch (caught) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = panne = humanizeError(caught);
      });
    }
  }
}

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({
    required this.team,
    required this.defaultAmountCents,
    required this.repository,
  });

  final PlatformTeam team;
  final int defaultAmountCents;
  final PlatformBillingRepository repository;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState
    extends _ActionDialogState<_RecordPaymentDialog> {
  late final _amount =
      TextEditingController(text: centsToInput(widget.defaultAmountCents));
  final _reference = TextEditingController();
  final _note = TextEditingController();
  String _method = 'virement';
  DateTime _receivedOn = ServerClock.now().toClub();

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = ServerClock.now().toClub();
    final picked = await nuitJour(
      context,
      titre: 'Reçu le',
      valeur: _receivedOn,
      premier: DateTime(now.year - 2),
      dernier: now,
    );
    if (picked != null) setState(() => _receivedOn = picked);
  }

  void _save() {
    final cents = parseEurosToCents(_amount.text);
    if (cents == null) {
      setState(() => error = 'Montant illisible. Exemple : 79 ou 79,50.');
      return;
    }
    run(() => widget.repository.recordPayment(
          clubId: widget.team.id,
          amountCents: cents,
          method: _method,
          receivedOn: _receivedOn,
          note: _note.text,
          reference: _reference.text,
        ));
  }

  @override
  Widget build(BuildContext context) => _nuit();
}

class _GrantDialog extends StatefulWidget {
  const _GrantDialog({
    required this.team,
    required this.trial,
    required this.repository,
  });

  final PlatformTeam team;
  final bool trial;
  final PlatformBillingRepository repository;

  @override
  State<_GrantDialog> createState() => _GrantDialogState();
}

class _GrantDialogState extends _ActionDialogState<_GrantDialog> {
  static const _choices = <(int months, int days)>[
    (0, 15),
    (1, 0),
    (3, 0),
    (6, 0),
    (12, 0),
  ];
  (int, int) _choice = (1, 0);
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().length < 2) {
      setState(() => error = 'Indique un motif : pilote, geste commercial…');
      return;
    }
    run(() => widget.repository.grantFreePeriod(
          clubId: widget.team.id,
          months: _choice.$1,
          days: _choice.$2,
          reason: _reason.text,
        ));
  }

  @override
  Widget build(BuildContext context) => _nuit();
}

class _RefundDialog extends StatefulWidget {
  const _RefundDialog({
    required this.team,
    required this.payment,
    required this.repository,
  });

  final PlatformTeam team;
  final PlatformPayment payment;
  final PlatformBillingRepository repository;

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends _ActionDialogState<_RefundDialog> {
  late final _amount =
      TextEditingController(text: centsToInput(widget.payment.refundableCents));
  final _reason = TextEditingController();
  late String _method = widget.payment.refundableByCard ? 'carte' : 'virement';
  // Même identifiant pour chaque nouvel essai : Stripe ne rembourse qu'une
  // fois même après un double appui.
  var _requestId = newRequestId();
  // PAY-08 : le retrait de l'accès se décide à chaque remboursement.
  bool _removeAccess = false;
  PendingCardRefund? _pending;

  Future<RecordedRefund> _requestCard(int cents) async {
    try {
      return await widget.repository.refundCard(
        paymentId: widget.payment.id!,
        amountCents: cents,
        reason: _reason.text,
        requestId: _requestId,
      );
    } on PendingCardRefund catch (pending) {
      // run() reconstruit le dialogue. Ne proposer ni second envoi ni suspension.
      _pending = pending;
      rethrow;
    } on RejectedCardRefund {
      // Refus définitif : rien n'est parti. Avec le même identifiant, Stripe
      // redonnerait ce refus à chaque nouvel essai.
      _requestId = newRequestId();
      rethrow;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final cents = parseEurosToCents(_amount.text);
    if (cents == null || cents < 1) {
      setState(() => error = 'Montant illisible. Exemple : 29 ou 29,50.');
      return;
    }
    if (cents > widget.payment.refundableCents) {
      setState(() => error = 'Au plus '
          '${formatEuros(widget.payment.refundableCents)} sur ce paiement.');
      return;
    }
    run(() async {
      final refund = _method == 'carte'
          ? await _requestCard(cents)
          : await widget.repository.recordManualRefund(
              paymentId: widget.payment.id!,
              amountCents: cents,
              method: _method,
              reason: _reason.text,
            );
      if (!_removeAccess) return refund;
      // Le remboursement est fait : un échec de suspension ne doit pas le
      // faire rejouer (un virement serait noté deux fois).
      try {
        await widget.repository
            .setClubAccess(clubId: widget.team.id, suspended: true);
        return refund.withAccessRemoved(true);
      } catch (_) {
        return refund.withAccessRemoved(false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _TermsDialog extends StatefulWidget {
  const _TermsDialog({
    required this.team,
    required this.billing,
    required this.repository,
  });

  final PlatformTeam team;
  final PlatformBilling billing;
  final PlatformBillingRepository repository;

  @override
  State<_TermsDialog> createState() => _TermsDialogState();
}

class _TermsDialogState extends _ActionDialogState<_TermsDialog> {
  late final _price = TextEditingController(
    text: centsToInput(widget.billing.basePriceCents ?? 7900),
  );
  late final _notes = TextEditingController(text: widget.billing.notes ?? '');

  @override
  void dispose() {
    _price.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final cents = parseEurosToCents(_price.text);
    if (cents == null) {
      setState(() => error = 'Tarif illisible. Exemple : 79 ou 59,50.');
      return;
    }
    run(() async {
      await widget.repository.setClubTerms(
        clubId: widget.team.id,
        basePriceCents: cents,
        notes: _notes.text,
      );
      return true;
    });
  }

  @override
  Widget build(BuildContext context) => _nuit();
}

class _BillingDetailsDialog extends StatefulWidget {
  const _BillingDetailsDialog({
    required this.team,
    required this.billing,
    required this.repository,
  });

  final PlatformTeam team;
  final PlatformBilling billing;
  final PlatformBillingRepository repository;

  @override
  State<_BillingDetailsDialog> createState() => _BillingDetailsDialogState();
}

class _BillingDetailsDialogState
    extends _ActionDialogState<_BillingDetailsDialog> {
  late final _name = TextEditingController(
    text: widget.billing.billingName ?? widget.team.name,
  );
  late final _address = TextEditingController(
    text: widget.billing.billingAddress ??
        widget.billing.contact.postalAddress ??
        '',
  );

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  void _save() => run(() async {
        await widget.repository.setClubBillingDetails(
          clubId: widget.team.id,
          name: _name.text,
          address: _address.text,
        );
        return true;
      });

  @override
  Widget build(BuildContext context) => _nuit();
}

/// Jour à la française, dans le fuseau de l'appareil.
String platformDay(DateTime? date) {
  if (date == null) return 'date inconnue';
  final local = date.toClub();
  return nuitJourEnMots(local);
}
