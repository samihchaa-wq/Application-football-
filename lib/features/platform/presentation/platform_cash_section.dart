import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/billing/presentation/invoice_download.dart';
import 'package:petit_filet/features/billing/presentation/platform_invoices_section.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

part 'platform_cash_nuit.dart';

/// Caisse du Gestionnaire : registre des encaissements, remboursements et
/// périodes offertes d'un mois ou d'une année, totaux, export, factures et
/// avoirs.
class PlatformCashSection extends ConsumerStatefulWidget {
  const PlatformCashSection({
    super.key,
    this.save = shareFile,
    this.onOpenClub,
    this.now,
  });

  final FileSaver save;

  /// Ouvre la fiche d'un club depuis une ligne du registre.
  final void Function(String clubId)? onOpenClub;

  /// Date de référence (tests).
  final DateTime? now;

  @override
  ConsumerState<PlatformCashSection> createState() =>
      _PlatformCashSectionState();
}

class _PlatformCashSectionState extends ConsumerState<PlatformCashSection> {
  late LedgerPeriod _period =
      LedgerPeriod.current(widget.now ?? ServerClock.now().toClub());

  void _redessine(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(platformLedgerProvider(_period));
    return _nuit(ledger);
  }

  Future<void> _export(PlatformLedger ledger) async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(ledgerToCsv(ledger)));
      await widget.save(bytes, '${_period.fileStem}.csv', 'text/csv');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('L’export n’a pas pu être préparé.')),
      );
    }
  }
}
