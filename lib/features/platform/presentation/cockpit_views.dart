import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';

part 'cockpit_nuit.dart';

/// Services affichés dans l'onglet « Services », dans l'ordre du menu.
const cockpitServices = <(String, String, IconData)>[
  ('base', 'Base de données', Icons.storage_outlined),
  ('site', 'Site', Icons.public_outlined),
  ('mail', 'E-mails', Icons.mail_outline),
  ('pay', 'Paiements', Icons.credit_card_outlined),
  ('code', 'Code', Icons.code_outlined),
  ('gmail', 'Boîte mail', Icons.inbox_outlined),
];

String cockpitServiceTitle(String id) =>
    cockpitServices.firstWhere((s) => s.$1 == id).$2;

String _mb(int? bytes) =>
    bytes == null ? 'Non mesuré' : '${(bytes / 1048576).round()} Mo';

String _n(int? value) => value == null ? 'Non mesuré' : '$value';

int? _daysLeft(DateTime now, DateTime? date) => date?.difference(now).inDays;

/// Un compteur d'incidents : inconnu s'il n'est pas mesuré, orange s'il est
/// au-dessus de zéro, vert sinon.
CockpitKind _countKind(int? count) => count == null
    ? CockpitKind.unknown
    : count > 0
        ? CockpitKind.warn
        : CockpitKind.ok;

CockpitKind _jobsKind(PlatformHealth? health) => health?.failedJobs == null
    ? CockpitKind.unknown
    : health!.failedJobs == 0
        ? CockpitKind.ok
        : CockpitKind.bad;

CockpitKind _siteKind(ServiceReport report) {
  final status = report.intValue('http_status');
  if (status == null) return CockpitKind.unknown;
  return status >= 200 && status < 400 ? CockpitKind.ok : CockpitKind.bad;
}

CockpitKind _mailKind(ServiceReport report) {
  final sent = report.intValue('sent_today');
  final limit = report.intValue('daily_limit');
  if (sent == null) return CockpitKind.unknown;
  return limit != null && sent >= limit * .8
      ? CockpitKind.warn
      : CockpitKind.ok;
}

CockpitKind _payKind(ServiceReport report) => switch (report.flag('live')) {
      null => CockpitKind.unknown,
      false => CockpitKind.warn,
      true => _countKind(report.intValue('failed_payments')),
    };

CockpitKind _backupKind(PlatformSnapshot snapshot) {
  final health = snapshot.health;
  if (health == null) return CockpitKind.unknown;
  final last = health.lastBackupAt;
  final age = last == null ? null : snapshot.fetchedAt.difference(last);
  return age == null || age > const Duration(hours: 36)
      ? CockpitKind.bad
      : age > const Duration(hours: 30)
          ? CockpitKind.warn
          : CockpitKind.ok;
}

CockpitKind _expiryKind(int? days) => days == null
    ? CockpitKind.unknown
    : days < 14
        ? CockpitKind.bad
        : days < 45
            ? CockpitKind.warn
            : CockpitKind.ok;

/// Lecture d'un service : valeur à afficher quand le service n'est pas lisible.
ServiceReport _report(AsyncValue<PlatformServices> services, String name) =>
    services.maybeWhen(
      data: (value) => value.report(name),
      loading: () => const ServiceReport(
        status: ServiceStatus.error,
        message: 'Chargement…',
      ),
      orElse: () => const ServiceReport.unavailable(),
    );
