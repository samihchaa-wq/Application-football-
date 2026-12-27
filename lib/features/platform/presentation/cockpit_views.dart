import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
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

// ---------------------------------------------------------------------------
// Aides de format : une valeur absente n'est jamais remplacée par zéro.
// ---------------------------------------------------------------------------

String _ago(DateTime now, DateTime? date) {
  if (date == null) return 'Non mesuré';
  final diff = now.difference(date);
  if (diff.inMinutes < 1) return 'à l’instant';
  if (diff.inHours < 1) return 'il y a ${diff.inMinutes} min';
  if (diff.inDays < 1) return 'il y a ${diff.inHours} h';
  return 'il y a ${diff.inDays} j';
}

String _day(DateTime? date) {
  if (date == null) return 'Non mesuré';
  final local = date.toClub();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _dayTime(DateTime? date) {
  if (date == null) return 'Non mesuré';
  final local = date.toClub();
  return '${_day(date)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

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

String _leftLabel(int? days) => days == null
    ? 'Non mesuré'
    : days < 0
        ? 'expiré'
        : 'dans $days jours';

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

CockpitTile _unavailableTile(
  String title,
  ServiceReport report,
  VoidCallback? onTap,
) =>
    CockpitTile(
      title: title,
      value: report.unavailableLabel,
      subtitle: report.message ?? 'Pas encore lu',
      kind: CockpitKind.unknown,
      onTap: onTap,
    );

// ---------------------------------------------------------------------------
// Accueil : une tuile par service
// ---------------------------------------------------------------------------

class CockpitHomeTiles extends StatelessWidget {
  const CockpitHomeTiles({
    required this.snapshot,
    required this.services,
    required this.onOpenService,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;
  final void Function(String id) onOpenService;

  @override
  Widget build(BuildContext context) {
    final now = snapshot.fetchedAt;
    final health = snapshot.health;

    final base = health == null
        ? CockpitTile(
            title: 'Base de données',
            value: 'Non mesuré',
            subtitle: 'Santé illisible',
            kind: CockpitKind.unknown,
            onTap: () => onOpenService('base'),
          )
        : CockpitTile(
            title: 'Base de données',
            value: (health.failedJobs ?? 0) == 0
                ? 'OK'
                : AppFormats.counted(health.failedJobs!, 'échec'),
            subtitle: health.failedJobs == null
                ? 'Tâches : non mesuré'
                : 'Tâches en échec sur 1 h : ${health.failedJobs}',
            kind: _jobsKind(health),
            onTap: () => onOpenService('base'),
          );

    final siteReport = _report(services, 'site');
    final site = !siteReport.isOk
        ? _unavailableTile('Site', siteReport, () => onOpenService('site'))
        : () {
            final status = siteReport.intValue('http_status');
            final up = status != null && status >= 200 && status < 400;
            return CockpitTile(
              title: 'Site',
              value: status == null
                  ? 'Non mesuré'
                  : up
                      ? 'En ligne'
                      : 'Erreur $status',
              subtitle:
                  'Réponse en ${_n(siteReport.intValue('latency_ms'))} ms',
              kind: _siteKind(siteReport),
              onTap: () => onOpenService('site'),
            );
          }();

    final brevoReport = _report(services, 'brevo');
    final mail = !brevoReport.isOk
        ? _unavailableTile('E-mails', brevoReport, () => onOpenService('mail'))
        : () {
            final sent = brevoReport.intValue('sent_today');
            final limit = brevoReport.intValue('daily_limit');
            return CockpitTile(
              title: 'E-mails',
              value: sent == null
                  ? 'Non mesuré'
                  : limit == null
                      ? '$sent'
                      : '$sent / $limit',
              subtitle: 'envoyés aujourd’hui',
              kind: _mailKind(brevoReport),
              onTap: () => onOpenService('mail'),
            );
          }();

    final stripeReport = _report(services, 'stripe');
    final pay = !stripeReport.isOk
        ? _unavailableTile(
            'Paiements', stripeReport, () => onOpenService('pay'))
        : () {
            final live = stripeReport.flag('live');
            return CockpitTile(
              title: 'Paiements',
              value: live == null
                  ? 'Non mesuré'
                  : live
                      ? 'Réel'
                      : 'Test',
              subtitle: live == false
                  ? 'Stripe n’est pas en réel'
                  : 'Échecs : ${_n(stripeReport.intValue('failed_payments'))}',
              kind: _payKind(stripeReport),
              onTap: () => onOpenService('pay'),
            );
          }();

    final githubReport = _report(services, 'github');
    final code = !githubReport.isOk
        ? _unavailableTile('Code', githubReport, () => onOpenService('code'))
        : CockpitTile(
            title: 'Code',
            value: _ago(now, githubReport.date('last_commit_at')),
            subtitle: githubReport.text('last_commit_message') ??
                'dernière modification',
            kind: CockpitKind.ok,
            onTap: () => onOpenService('code'),
          );

    final backup = CockpitTile(
      title: 'Sauvegarde',
      value: _ago(now, health?.lastBackupAt),
      subtitle: health?.lastBackupAt == null
          ? 'Aucune trouvée'
          : _dayTime(health!.lastBackupAt),
      kind: _backupKind(snapshot),
      onTap: () => onOpenService('base'),
    );

    return CockpitGrid(tiles: [base, site, mail, pay, code, backup]);
  }
}

// ---------------------------------------------------------------------------
// Onglet Services
// ---------------------------------------------------------------------------

class ServicesHub extends StatelessWidget {
  const ServicesHub({
    required this.snapshot,
    required this.services,
    required this.onOpen,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;
  final void Function(String id) onOpen;

  String _summary(String id) {
    switch (id) {
      case 'base':
        final failed = snapshot.health?.failedJobs;
        return failed == null
            ? 'Non mesuré'
            : '${AppFormats.counted(failed, 'tâche')} en échec (1 h)';
      case 'site':
        final r = _report(services, 'site');
        return r.isOk
            ? 'Réponse ${_n(r.intValue('http_status'))}'
            : r.unavailableLabel;
      case 'mail':
        final r = _report(services, 'brevo');
        return r.isOk
            ? '${_n(r.intValue('sent_today'))} aujourd’hui'
            : r.unavailableLabel;
      case 'pay':
        final r = _report(services, 'stripe');
        return r.isOk
            ? (r.flag('live') == true ? 'Réel' : 'Test')
            : r.unavailableLabel;
      case 'code':
        final r = _report(services, 'github');
        return r.isOk
            ? _ago(snapshot.fetchedAt, r.date('last_commit_at'))
            : r.unavailableLabel;
      default:
        return _report(services, 'gmail').unavailableLabel;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (id, title, icon) in cockpitServices)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: Key('cockpit-service-$id'),
                  leading: Icon(icon),
                  title: Text(title),
                  subtitle: Text(_summary(id)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpen(id),
                ),
              ),
            ),
        ],
      );
}

/// Fiche détaillée d'un service.
class ServiceDetail extends StatelessWidget {
  const ServiceDetail({
    required this.id,
    required this.snapshot,
    required this.services,
    super.key,
  });

  final String id;
  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;

  @override
  Widget build(BuildContext context) {
    final now = snapshot.fetchedAt;
    switch (id) {
      case 'base':
        final health = snapshot.health;
        final totals = snapshot.totals;
        return CockpitCard(title: 'Base de données', children: [
          CockpitRow('Tâches en échec (1 h)', _n(health?.failedJobs)),
          CockpitRow('Notifications envoyées (1 h)', _n(health?.sentPush)),
          CockpitRow('Notifications en échec (1 h)', _n(health?.failedPush)),
          CockpitRow(
              'Dernière sauvegarde',
              health?.lastBackupAt == null
                  ? 'Aucune trouvée'
                  : _dayTime(health!.lastBackupAt)),
          CockpitRow('Taille de la base', _mb(health?.databaseBytes)),
          CockpitRow('Fichiers stockés', _mb(health?.storageBytes)),
          CockpitRow('Clubs', _n(totals.clubs)),
          CockpitRow('Comptes', _n(totals.members)),
          CockpitRow('Visites aujourd’hui', _n(totals.visitsToday)),
          CockpitRow('Personnes sur 7 jours', _n(totals.people7d)),
        ]);
      case 'site':
        final site = _report(services, 'site');
        final cf = _report(services, 'cloudflare');
        return Column(children: [
          CockpitCard(title: 'Site', children: [
            if (!site.isOk)
              _unavailableRow(site)
            else ...[
              CockpitRow('Réponse', _n(site.intValue('http_status'))),
              CockpitRow(
                  'Temps de réponse', '${_n(site.intValue('latency_ms'))} ms'),
            ],
          ]),
          const SizedBox(height: 12),
          CockpitCard(title: 'Cloudflare', children: [
            if (!cf.isOk)
              _unavailableRow(cf)
            else ...[
              CockpitRow('Zone', cf.text('zone_status') ?? 'Non mesuré'),
              CockpitRow('Offre', cf.text('plan') ?? 'Non mesuré'),
              CockpitRow(
                'Certificat',
                cf.date('certificate_expires_at') == null
                    ? 'Non mesuré'
                    : 'expire le ${_day(cf.date('certificate_expires_at'))}',
                kind: _expiryKind(
                    _daysLeft(now, cf.date('certificate_expires_at'))),
              ),
              CockpitRow(
                  'DMARC',
                  cf.text('dmarc_policy') ??
                      (cf.flag('dmarc_checked') == true
                          ? 'Absent'
                          : 'Non mesuré')),
              for (final d in cf.rows('deployments') ?? const [])
                CockpitRow(
                  _dayTime(DateTime.tryParse('${d['created_at']}')),
                  '${d['status'] ?? '?'} · ${d['message'] ?? ''}',
                  kind: d['status'] == 'success'
                      ? CockpitKind.ok
                      : CockpitKind.warn,
                ),
            ],
          ]),
        ]);
      case 'mail':
        final b = _report(services, 'brevo');
        return CockpitCard(title: 'E-mails (Brevo)', children: [
          if (!b.isOk)
            _unavailableRow(b)
          else ...[
            CockpitRow(
                'Envoyés aujourd’hui',
                b.intValue('daily_limit') == null
                    ? _n(b.intValue('sent_today'))
                    : '${_n(b.intValue('sent_today'))} / ${b.intValue('daily_limit')}'),
            CockpitRow('Envoyés (14 j)', _n(b.intValue('sent_14d'))),
            CockpitRow('Livrés (14 j)', _n(b.intValue('delivered_14d'))),
            CockpitRow(
                'Rebonds durs (14 j)', _n(b.intValue('hard_bounces_14d'))),
            CockpitRow(
                'Rebonds mous (14 j)', _n(b.intValue('soft_bounces_14d'))),
            CockpitRow('Signalés spam (14 j)', _n(b.intValue('spam_14d'))),
            CockpitRow('Offre', b.text('plan_type') ?? 'Non mesuré'),
          ],
        ]);
      case 'pay':
        final s = _report(services, 'stripe');
        return CockpitCard(title: 'Paiements (Stripe)', children: [
          if (!s.isOk)
            _unavailableRow(s)
          else ...[
            CockpitRow(
                'Mode',
                s.flag('live') == null
                    ? 'Non mesuré'
                    : s.flag('live')!
                        ? 'Réel'
                        : 'Test',
                kind:
                    s.flag('live') == true ? CockpitKind.ok : CockpitKind.warn),
            CockpitRow(
                'Solde disponible',
                s.intValue('available_cents') == null
                    ? 'Non mesuré'
                    : formatEuros(s.intValue('available_cents')!)),
            CockpitRow(
                'Solde en attente',
                s.intValue('pending_cents') == null
                    ? 'Non mesuré'
                    : formatEuros(s.intValue('pending_cents')!)),
            CockpitRow(
                'Abonnements actifs', _n(s.intValue('active_subscriptions'))),
            CockpitRow('Paiements échoués', _n(s.intValue('failed_payments'))),
            CockpitRow('Litiges', _n(s.intValue('disputes'))),
          ],
        ]);
      case 'code':
        final g = _report(services, 'github');
        return CockpitCard(title: 'Code (GitHub)', children: [
          if (!g.isOk)
            _unavailableRow(g)
          else ...[
            CockpitRow('Dernière modification',
                '${_dayTime(g.date('last_commit_at'))}\n${g.text('last_commit_message') ?? ''}'),
            CockpitRow('Changements en cours', _n(g.intValue('open_pulls'))),
            for (final r in g.rows('runs') ?? const [])
              CockpitRow(
                '${r['name']}',
                '${r['conclusion'] ?? 'en cours'} · ${_dayTime(DateTime.tryParse('${r['at']}'))}',
                kind: r['conclusion'] == 'success'
                    ? CockpitKind.ok
                    : r['conclusion'] == null
                        ? CockpitKind.unknown
                        : CockpitKind.warn,
              ),
          ],
        ]);
      default:
        return CockpitCard(title: 'Boîte mail', children: [
          _unavailableRow(_report(services, 'gmail')),
        ]);
    }
  }

  Widget _unavailableRow(ServiceReport report) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          NotLinkedChip(report.unavailableLabel),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              report.message ?? '',
              style: TextStyle(color: AppTheme.textFaint, fontSize: 13),
            ),
          ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Onglet Risques : échéances et seuils, uniquement des valeurs lues
// ---------------------------------------------------------------------------

class RisksView extends StatelessWidget {
  const RisksView({
    required this.snapshot,
    required this.services,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;

  @override
  Widget build(BuildContext context) {
    final now = snapshot.fetchedAt;
    final cf = _report(services, 'cloudflare');
    final domain = _report(services, 'domain');
    final brevo = _report(services, 'brevo');
    final stripe = _report(services, 'stripe');
    final certDate = cf.isOk ? cf.date('certificate_expires_at') : null;
    final domainDate = domain.isOk ? domain.date('expires_at') : null;
    final backup = snapshot.health?.lastBackupAt;
    final sent = brevo.isOk ? brevo.intValue('sent_today') : null;
    final limit = brevo.isOk ? brevo.intValue('daily_limit') : null;
    final dmarc = cf.isOk ? cf.text('dmarc_policy') : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CockpitCard(title: 'Dates à ne pas rater', children: [
          CockpitRow(
            'Certificat du site',
            certDate == null
                ? cf.unavailableLabel
                : '${_day(certDate)} · ${_leftLabel(_daysLeft(now, certDate))}',
            kind: certDate == null
                ? CockpitKind.unknown
                : _expiryKind(_daysLeft(now, certDate)),
          ),
          CockpitRow(
            'Nom de domaine',
            domainDate == null
                ? domain.unavailableLabel
                : '${_day(domainDate)} · ${_leftLabel(_daysLeft(now, domainDate))}',
            kind: domainDate == null
                ? CockpitKind.unknown
                : _expiryKind(_daysLeft(now, domainDate)),
          ),
          CockpitRow(
            'Dernière sauvegarde',
            backup == null ? 'Aucune trouvée' : _ago(now, backup),
            kind: backup == null ||
                    now.difference(backup) > const Duration(hours: 36)
                ? CockpitKind.bad
                : now.difference(backup) > const Duration(hours: 30)
                    ? CockpitKind.warn
                    : CockpitKind.ok,
          ),
        ]),
        const SizedBox(height: 12),
        CockpitCard(title: 'Seuils et sécurité', children: [
          CockpitRow(
            'E-mails du jour',
            sent == null
                ? brevo.unavailableLabel
                : limit == null
                    ? '$sent'
                    : '$sent / $limit',
            kind: sent == null
                ? CockpitKind.unknown
                : (limit != null && sent >= limit * .8)
                    ? CockpitKind.warn
                    : CockpitKind.ok,
          ),
          CockpitRow(
            'Protection anti-usurpation (DMARC)',
            dmarc ?? cf.unavailableLabel,
            kind: dmarc == null
                ? CockpitKind.unknown
                : dmarc == 'none'
                    ? CockpitKind.warn
                    : CockpitKind.ok,
          ),
          CockpitRow(
            'Paiements',
            !stripe.isOk
                ? stripe.unavailableLabel
                : stripe.flag('live') == true
                    ? 'Réel'
                    : 'Test (pas encore en réel)',
            kind: !stripe.isOk
                ? CockpitKind.unknown
                : stripe.flag('live') == true
                    ? CockpitKind.ok
                    : CockpitKind.warn,
          ),
          CockpitRow(
            'Paiements échoués',
            stripe.isOk
                ? _n(stripe.intValue('failed_payments'))
                : stripe.unavailableLabel,
            kind: !stripe.isOk
                ? CockpitKind.unknown
                : _countKind(stripe.intValue('failed_payments')),
          ),
          CockpitRow(
            'Rebonds durs d’e-mails (14 j)',
            brevo.isOk
                ? _n(brevo.intValue('hard_bounces_14d'))
                : brevo.unavailableLabel,
            kind: !brevo.isOk
                ? CockpitKind.unknown
                : _countKind(brevo.intValue('hard_bounces_14d')),
          ),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Capacités : jauge en anneau pour les seuls quotas connus
// ---------------------------------------------------------------------------

class CockpitGauges extends StatelessWidget {
  const CockpitGauges({
    required this.snapshot,
    required this.services,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;

  @override
  Widget build(BuildContext context) {
    final brevo = _report(services, 'brevo');
    final sent = brevo.isOk ? brevo.intValue('sent_today') : null;
    final limit = brevo.isOk ? brevo.intValue('daily_limit') : null;
    final backup = snapshot.health?.lastBackupAt;
    final backupHours =
        backup == null ? null : snapshot.fetchedAt.difference(backup).inHours;
    return CockpitCard(title: 'Jauges', children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: 12,
          runSpacing: 12,
          children: [
            if (sent != null && limit != null && limit > 0)
              RingGauge(
                fraction: sent / limit,
                center: '$sent',
                label: 'E-mails / $limit par jour',
                color: sent >= limit * .8 ? AppTheme.warning : AppTheme.success,
              ),
            if (backupHours != null)
              RingGauge(
                fraction: backupHours / 36,
                center: '$backupHours h',
                label: 'Âge de la sauvegarde (limite 36 h)',
                color: backupHours > 30 ? AppTheme.warning : AppTheme.success,
              ),
            if (snapshot.totals.people7d != null &&
                snapshot.totals.members != null &&
                snapshot.totals.members! > 0)
              RingGauge(
                fraction: snapshot.totals.people7d! / snapshot.totals.members!,
                center:
                    '${snapshot.totals.people7d}/${snapshot.totals.members}',
                label: 'Comptes actifs sur 7 jours',
                color: AppTheme.defaultAccent,
              ),
          ],
        ),
      ),
    ]);
  }
}
