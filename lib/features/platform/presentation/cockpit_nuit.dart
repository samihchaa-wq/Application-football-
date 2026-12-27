part of 'cockpit_views.dart';

// Le poste de contrôle, nouveau design. Les états viennent des mêmes règles
// que l'ancien ; un état se lit au dessin, pas seulement à la couleur.

class GestEtat extends StatelessWidget {
  const GestEtat(this.etat, {this.taille = 22, super.key});

  final CockpitKind etat;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final (icone, couleur, dit) = switch (etat) {
      CockpitKind.ok => (NuitIcones.check, NuitCouleurs.gagne, 'Tout va bien'),
      CockpitKind.warn => (
          NuitIcones.alerte,
          NuitCouleurs.ambre,
          'À surveiller'
        ),
      CockpitKind.bad => (NuitIcones.erreur, NuitCouleurs.perdu, 'À regarder'),
      CockpitKind.unknown => (NuitIcones.info, NuitCouleurs.gris, 'Non mesuré'),
    };
    return Icon(icone, size: taille, color: couleur, semanticLabel: dit);
  }
}

/// Un nom, sa valeur à droite, son état devant.
class GestRang extends StatelessWidget {
  const GestRang(this.nom, this.valeur, {this.etat, this.dit, super.key});

  final String nom;
  final String valeur;
  final String? dit;
  final CockpitKind? etat;

  @override
  Widget build(BuildContext context) => NuitLigne(
        avant: etat == null ? null : GestEtat(etat!),
        nom: nom,
        dit: dit,
        etat: valeur,
        couleurEtat: NuitCouleurs.encre,
      );
}

class GestTuile extends StatelessWidget {
  const GestTuile(
    this.nom,
    this.valeur,
    this.dit, {
    this.etat,
    this.onTap,
    super.key,
  });

  final String nom;
  final String valeur;
  final String dit;
  final CockpitKind? etat;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: onTap != null,
          child: NuitAppui(
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
              decoration: BoxDecoration(
                color: NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(nom, style: NuitTexte.petit.enGris),
                      ),
                      if (etat != null) GestEtat(etat!),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valeur,
                    style: NuitTexte.grand.enChiffres.copyWith(height: 29 / 24),
                  ),
                  Text(dit, style: NuitTexte.petit.enGris),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Les tuiles, deux par deux, à la même hauteur.
class GestTuiles extends StatelessWidget {
  const GestTuiles(this.tuiles, {this.haut = 10, super.key});

  final List<Widget> tuiles;
  final double haut;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(10, haut, 10, 10),
        child: Column(
          children: [
            for (var i = 0; i < tuiles.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tuiles[i]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: i + 1 < tuiles.length
                          ? tuiles[i + 1]
                          : const SizedBox(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
}

/// Une bulle qui n'a qu'une phrase à dire.
class GestMot extends StatelessWidget {
  const GestMot(this.titre, this.texte, {super.key});

  final String titre;
  final String texte;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: titre,
        interieur: NuitBulle.dans,
        child: Text(texte, style: NuitTexte.texte.enGris),
      );
}

/// Des lignes dans une bulle qui porte leur titre.
class GestListe extends StatelessWidget {
  const GestListe(this.titre, this.lignes, {this.droite, super.key});

  final String? titre;
  final String? droite;
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => NuitBulle(
        titre: titre,
        droite: droite,
        child: NuitLignes(lignes),
      );
}

String _quand(DateTime now, DateTime? date) {
  if (date == null) return 'Non mesuré';
  final d = now.difference(date);
  if (d.inMinutes < 1) return 'À l’instant';
  if (d.inHours < 1) return 'Il y a ${d.inMinutes} min';
  if (d.inDays < 1) return 'Il y a ${d.inHours} h';
  return 'Il y a ${AppFormats.counted(d.inDays, 'jour')}';
}

/// « Aujourd'hui à 4h30 », « 23 décembre à 4h30 ». Avec [nuit], ce qui s'est
/// passé avant le jour dit « Cette nuit à 4h30 ».
String gestJourHeure(DateTime now, DateTime? date, {bool nuit = false}) {
  if (date == null) return 'Non mesuré';
  final l = date.toClub();
  final n = now.toClub();
  final jours = DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(l.year, l.month, l.day))
      .inDays;
  final jour = switch (jours) {
    0 => nuit && l.hour < 6 ? 'Cette nuit' : 'Aujourd’hui',
    1 => 'Hier',
    _ => nuitJourEnMots(l),
  };
  return '$jour à ${l.hour}h${l.minute.toString().padLeft(2, '0')}';
}

String _secondes(int? ms) => ms == null
    ? 'Non mesuré'
    : '${(ms / 1000).toStringAsFixed(2).replaceAll('.', ',')} '
        'seconde${ms >= 2000 ? 's' : ''}';

String _offre(String? plan) => switch (plan?.toLowerCase()) {
      null => 'Non mesuré',
      'free' => 'Gratuite',
      _ => plan!,
    };

String _duJour(ServiceReport r) {
  final sent = r.intValue('sent_today');
  final limit = r.intValue('daily_limit');
  return sent == null
      ? 'Non mesuré'
      : limit == null
          ? '$sent'
          : '$sent sur $limit';
}

String _mode(ServiceReport r) => switch (r.flag('live')) {
      null => 'Non mesuré',
      true => 'En réel',
      false => 'En test',
    };

typedef _Service = ({
  String id,
  IconData icone,
  String nom,
  String valeur,
  String dit,
  CockpitKind etat,
});

List<_Service> _lesServices(
  PlatformSnapshot snapshot,
  AsyncValue<PlatformServices> services,
) {
  final now = snapshot.fetchedAt;
  final attend = services.isLoading && !services.hasValue;
  _Service service(
    String id,
    IconData icone,
    String nom,
    String rapport,
    (String, String, CockpitKind) Function(ServiceReport r) lit,
  ) {
    final r = _report(services, rapport);
    final (valeur, dit, etat) = attend
        ? ('Un instant…', 'Lecture en cours', CockpitKind.unknown)
        : r.isOk
            ? lit(r)
            : r.isNotConfigured
                ? ('Non reliée', 'Pas encore branchée', CockpitKind.unknown)
                : ('Indisponible', 'N’a pas répondu', CockpitKind.unknown);
    return (
      id: id,
      icone: icone,
      nom: nom,
      valeur: valeur,
      dit: dit,
      etat: etat,
    );
  }

  final echecs = snapshot.health?.failedJobs;
  return [
    (
      id: 'base',
      icone: NuitIcones.base,
      nom: 'Base de données',
      valeur: switch (echecs) {
        null => 'Non mesuré',
        0 => 'OK',
        _ => AppFormats.counted(echecs, 'échec'),
      },
      dit: switch (echecs) {
        null => 'Tâches non mesurées',
        0 => 'Aucune tâche en échec',
        _ => 'Tâches, sur 1 heure',
      },
      etat: _jobsKind(snapshot.health),
    ),
    service('site', NuitIcones.site, 'Site', 'site', (r) {
      final etat = _siteKind(r);
      return (
        switch (etat) {
          CockpitKind.ok => 'En ligne',
          CockpitKind.bad => 'Erreur ${r.intValue('http_status')}',
          _ => 'Non mesuré',
        },
        r.intValue('latency_ms') == null
            ? 'Temps de réponse non mesuré'
            : 'Répond en ${_secondes(r.intValue('latency_ms'))}',
        etat,
      );
    }),
    service(
      'mail',
      NuitIcones.mail,
      'E-mails',
      'brevo',
      (r) => (_duJour(r), 'envoyés aujourd’hui', _mailKind(r)),
    ),
    service('pay', NuitIcones.carte, 'Paiements', 'stripe', (r) {
      final n = r.intValue('failed_payments');
      return (
        _mode(r),
        r.flag('live') == false
            ? 'Les cartes ne sont pas encore débitées'
            : switch (n) {
                null => 'Échecs non mesurés',
                0 => 'Aucun échec',
                _ => AppFormats.counted(n, 'échec'),
              },
        _payKind(r),
      );
    }),
    service(
      'code',
      NuitIcones.code,
      'Code',
      'github',
      (r) => (
        _quand(now, r.date('last_commit_at')),
        r.text('last_commit_message') ?? 'Dernière modification',
        CockpitKind.ok,
      ),
    ),
    service(
      'gmail',
      NuitIcones.dossier,
      'Boîte mail',
      'gmail',
      (r) => ('Reliée', '', CockpitKind.ok),
    ),
  ];
}

/// Accueil : une tuile par service, et la sauvegarde.
class GestServicesTuiles extends StatelessWidget {
  const GestServicesTuiles({
    required this.snapshot,
    required this.services,
    required this.ouvre,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;
  final void Function(String id) ouvre;

  @override
  Widget build(BuildContext context) {
    final sauvegarde = snapshot.health?.lastBackupAt;
    return NuitBulle(
      titre: 'Services',
      child: GestTuiles([
        for (final s in _lesServices(snapshot, services).take(5))
          GestTuile(
            s.nom,
            s.valeur,
            s.dit,
            etat: s.etat,
            onTap: () => ouvre(s.id),
          ),
        GestTuile(
          'Sauvegarde',
          _quand(snapshot.fetchedAt, sauvegarde),
          sauvegarde == null
              ? 'Aucune trouvée'
              : gestJourHeure(snapshot.fetchedAt, sauvegarde, nuit: true),
          etat: _backupKind(snapshot),
          onTap: () => ouvre('base'),
        ),
      ]),
    );
  }
}

class GestServices extends StatelessWidget {
  const GestServices({
    required this.snapshot,
    required this.services,
    required this.ouvre,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;
  final void Function(String id) ouvre;

  @override
  Widget build(BuildContext context) => GestListe(null, [
        for (final s in _lesServices(snapshot, services))
          NuitLigne(
            key: Key('cockpit-service-${s.id}'),
            icone: s.icone,
            nom: s.nom,
            dit: s.dit.isEmpty ? null : s.dit,
            apres: _Fin(s.valeur, s.etat),
            onTap: () => ouvre(s.id),
          ),
      ]);
}

/// La valeur, son état, et le chevron.
class _Fin extends StatelessWidget {
  const _Fin(this.valeur, this.etat);

  final String valeur;
  final CockpitKind etat;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .27,
            ),
            child: Text(
              valeur,
              textAlign: TextAlign.right,
              style: NuitTexte.texte.enChiffres,
            ),
          ),
          const SizedBox(width: 12),
          GestEtat(etat),
          const SizedBox(width: 12),
          const Icon(NuitIcones.suiv, size: 22, color: NuitCouleurs.gris),
        ],
      );
}

String gestServiceNom(String id) => cockpitServiceTitle(id);

(String, CockpitKind) _protection(ServiceReport cf) {
  if (!cf.isOk) return ('Indisponible', CockpitKind.unknown);
  final p = cf.text('dmarc_policy');
  if (p == null && cf.flag('dmarc_checked') != true) {
    return ('Non mesuré', CockpitKind.unknown);
  }
  return p == null || p == 'none'
      ? ('Pas activée', CockpitKind.warn)
      : ('Activée', CockpitKind.ok);
}

const _ditProtection = 'Empêche d’envoyer des e-mails en ton nom (DMARC)';

Widget _echeance(
  String nom,
  String quoi,
  DateTime now,
  ServiceReport r,
  String cle,
) {
  final date = r.isOk ? r.date(cle) : null;
  final n = _daysLeft(now, date);
  return GestRang(
    nom,
    date == null
        ? (r.isOk ? 'Non mesuré' : 'Indisponible')
        : nuitJourEnMots(date.toClub(), annee: true),
    etat: _expiryKind(n),
    dit: n == null
        ? quoi
        : '$quoi, ${n < 0 ? 'dépassé' : n == 0 ? 'aujourd’hui' : 'dans ${AppFormats.counted(n, 'jour')}'}',
  );
}

const _ditCertificat = 'Le cadenas du site';

/// La fiche d'un service.
class GestService extends StatelessWidget {
  const GestService({
    required this.id,
    required this.snapshot,
    required this.services,
    super.key,
  });

  final String id;
  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;

  Widget _muet(String titre, ServiceReport r) => NuitBulle(
        titre: titre,
        interieur: NuitBulle.dans,
        child: Text(
          services.isLoading && !services.hasValue
              ? 'Un instant…'
              : r.isNotConfigured
                  ? 'Ce service n’est pas encore relié au poste de contrôle.'
                  : 'Ce service n’a pas répondu. Réessaie dans un instant.',
          style: NuitTexte.texte.enGris,
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (id) {
          'base' => [
              GestListe('Base de données', gestSante(snapshot)),
              GestListe('Utilisation', gestChiffres(snapshot)),
            ],
          'site' => _site(),
          'mail' => _mail(),
          'pay' => _paiements(),
          'code' => _code(),
          _ => [_muet('Boîte mail', _report(services, 'gmail'))],
        },
      );

  List<Widget> _site() {
    final site = _report(services, 'site');
    final cf = _report(services, 'cloudflare');
    final (protege, etat) = _protection(cf);
    final envois = cf.rows('deployments') ?? const [];
    return [
      if (!site.isOk)
        _muet('Site', site)
      else
        GestListe('Site', [
          GestRang(
            'Réponse',
            switch (_siteKind(site)) {
              CockpitKind.ok => 'En ligne',
              CockpitKind.bad => 'Erreur ${site.intValue('http_status')}',
              _ => 'Non mesuré',
            },
            etat: _siteKind(site),
          ),
          GestRang('Temps de réponse', _secondes(site.intValue('latency_ms'))),
        ]),
      if (!cf.isOk)
        _muet('Cloudflare, qui protège le site', cf)
      else ...[
        GestListe('Cloudflare, qui protège le site', [
          GestRang(
            'Zone',
            switch (cf.text('zone_status')) {
              null => 'Non mesuré',
              'active' => 'Active',
              final z => z,
            },
            etat: switch (cf.text('zone_status')) {
              null => CockpitKind.unknown,
              'active' => CockpitKind.ok,
              _ => CockpitKind.warn,
            },
          ),
          GestRang('Offre', _offre(cf.text('plan'))),
          _echeance(
            'Certificat',
            _ditCertificat,
            snapshot.fetchedAt,
            cf,
            'certificate_expires_at',
          ),
          GestRang(
            'Protection des e-mails',
            protege,
            etat: etat,
            dit: _ditProtection,
          ),
        ]),
        if (envois.isNotEmpty)
          GestListe('Dernières mises en ligne', [
            for (final d in envois)
              GestRang(
                gestJourHeure(
                  snapshot.fetchedAt,
                  DateTime.tryParse('${d['created_at']}'),
                ),
                d['status'] == 'success' ? 'Réussie' : '${d['status'] ?? '?'}',
                dit: d['message'] as String?,
                etat: d['status'] == 'success'
                    ? CockpitKind.ok
                    : CockpitKind.warn,
              ),
          ]),
      ],
    ];
  }

  List<Widget> _mail() {
    final b = _report(services, 'brevo');
    if (!b.isOk) return [_muet('E-mails, par Brevo', b)];
    return [
      GestListe('E-mails, par Brevo', [
        GestRang('Envoyés aujourd’hui', _duJour(b), etat: _mailKind(b)),
        GestRang('Offre', _offre(b.text('plan_type'))),
      ]),
      GestListe('Sur 14 jours', [
        GestRang('Envoyés', _n(b.intValue('sent_14d'))),
        GestRang('Arrivés', _n(b.intValue('delivered_14d'))),
        GestRang(
          'Adresses fausses',
          _n(b.intValue('hard_bounces_14d')),
          etat: _countKind(b.intValue('hard_bounces_14d')),
          dit: 'L’e-mail est revenu pour de bon',
        ),
        GestRang(
          'Boîtes pleines ou en panne',
          _n(b.intValue('soft_bounces_14d')),
        ),
        GestRang('Signalés comme spam', _n(b.intValue('spam_14d'))),
      ]),
    ];
  }

  List<Widget> _paiements() {
    final s = _report(services, 'stripe');
    if (!s.isOk) return [_muet('Paiements, par Stripe', s)];
    String argent(String cle) => switch (s.intValue(cle)) {
          null => 'Non mesuré',
          final c => formatEuros(c),
        };
    return [
      GestListe('Paiements, par Stripe', [
        GestRang(
          'Mode',
          _mode(s),
          etat: s.flag('live') == true ? CockpitKind.ok : CockpitKind.warn,
        ),
        GestRang('Abonnements actifs', _n(s.intValue('active_subscriptions'))),
        GestRang(
          'Paiements échoués',
          _n(s.intValue('failed_payments')),
          etat: _countKind(s.intValue('failed_payments')),
        ),
        GestRang(
          'Contestations',
          _n(s.intValue('disputes')),
          etat: _countKind(s.intValue('disputes')),
        ),
      ]),
      GestListe('Argent chez Stripe', [
        GestRang('Disponible', argent('available_cents')),
        GestRang('En attente', argent('pending_cents')),
      ]),
    ];
  }

  List<Widget> _code() {
    final g = _report(services, 'github');
    if (!g.isOk) return [_muet('Code, sur GitHub', g)];
    final essais = g.rows('runs') ?? const [];
    return [
      GestListe('Code, sur GitHub', [
        GestRang(
          'Dernière modification',
          gestJourHeure(snapshot.fetchedAt, g.date('last_commit_at')),
          dit: g.text('last_commit_message'),
        ),
        GestRang('Changements en cours', _n(g.intValue('open_pulls'))),
      ]),
      if (essais.isNotEmpty)
        GestListe('Vérifications automatiques', [
          for (final r in essais)
            GestRang(
              '${r['name']}',
              switch (r['conclusion']) {
                null => 'En cours',
                'success' => 'Réussie',
                'failure' => 'En échec',
                final autre => '$autre',
              },
              dit: gestJourHeure(
                snapshot.fetchedAt,
                DateTime.tryParse('${r['at']}'),
              ),
              etat: switch (r['conclusion']) {
                null => CockpitKind.unknown,
                'success' => CockpitKind.ok,
                _ => CockpitKind.warn,
              },
            ),
        ]),
    ];
  }
}

List<Widget> gestSante(PlatformSnapshot s) => [
      GestRang('Tâches en échec, 1 heure', _n(s.health?.failedJobs)),
      GestRang('Notifications en échec, 1 heure', _n(s.health?.failedPush)),
      GestRang('Notifications envoyées, 1 heure', _n(s.health?.sentPush)),
      GestRang(
        'Dernière sauvegarde',
        s.health != null && s.health!.lastBackupAt == null
            ? 'Aucune trouvée'
            : gestJourHeure(s.fetchedAt, s.health?.lastBackupAt),
      ),
      GestRang('Taille de la base', _mb(s.health?.databaseBytes)),
      GestRang('Fichiers stockés', _mb(s.health?.storageBytes)),
    ];

List<Widget> gestChiffres(PlatformSnapshot s) => [
      GestRang('Clubs', _n(s.totals.clubs)),
      GestRang('Comptes', _n(s.totals.members)),
      GestRang('Effectif total', _n(s.totals.players)),
      GestRang('Visites aujourd’hui', _n(s.totals.visitsToday)),
      GestRang('Personnes sur 7 jours', _n(s.totals.people7d)),
    ];

class GestRisques extends StatelessWidget {
  const GestRisques({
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
    final domaine = _report(services, 'domain');
    final b = _report(services, 'brevo');
    final s = _report(services, 'stripe');
    final (protege, etatProtege) = _protection(cf);
    Widget lu(
      ServiceReport r,
      String nom,
      String Function() valeur,
      CockpitKind Function() etat, {
      String? dit,
    }) =>
        GestRang(
          nom,
          r.isOk ? valeur() : 'Indisponible',
          etat: r.isOk ? etat() : CockpitKind.unknown,
          dit: dit,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestListe('Dates à ne pas rater', [
          _echeance(
            'Certificat du site',
            _ditCertificat,
            now,
            cf,
            'certificate_expires_at',
          ),
          _echeance(
            'Nom de domaine',
            AppConfig.supportEmail.split('@').last,
            now,
            domaine,
            'expires_at',
          ),
          GestRang(
            'Dernière sauvegarde',
            snapshot.health != null && snapshot.health!.lastBackupAt == null
                ? 'Aucune trouvée'
                : _quand(now, snapshot.health?.lastBackupAt),
            etat: _backupKind(snapshot),
          ),
        ]),
        GestListe('Seuils et sécurité', [
          lu(b, 'E-mails du jour', () => _duJour(b), () => _mailKind(b)),
          GestRang(
            'Protection des e-mails',
            protege,
            etat: etatProtege,
            dit: _ditProtection,
          ),
          lu(
            s,
            'Paiements',
            () => _mode(s),
            () => s.flag('live') == true ? CockpitKind.ok : CockpitKind.warn,
          ),
          lu(
            s,
            'Paiements échoués',
            () => _n(s.intValue('failed_payments')),
            () => _countKind(s.intValue('failed_payments')),
          ),
          lu(
            b,
            'Adresses e-mail fausses',
            () => _n(b.intValue('hard_bounces_14d')),
            () => _countKind(b.intValue('hard_bounces_14d')),
            dit: 'Sur 14 jours',
          ),
        ]),
      ],
    );
  }
}

class GestJauges extends StatelessWidget {
  const GestJauges({
    required this.snapshot,
    required this.services,
    super.key,
  });

  final PlatformSnapshot snapshot;
  final AsyncValue<PlatformServices> services;

  @override
  Widget build(BuildContext context) {
    final b = _report(services, 'brevo');
    final envoyes = b.intValue('sent_today');
    final limite = b.intValue('daily_limit');
    final sauvegarde = snapshot.health?.lastBackupAt;
    final heures = sauvegarde == null
        ? null
        : snapshot.fetchedAt.difference(sauvegarde).inHours;
    final venus = snapshot.totals.people7d;
    final comptes = snapshot.totals.members;
    Color couleur(CockpitKind k) => switch (k) {
          CockpitKind.warn => NuitCouleurs.ambre,
          CockpitKind.bad => NuitCouleurs.perdu,
          _ => NuitCouleurs.gagne,
        };
    final jauges = [
      if (b.isOk && envoyes != null && limite != null && limite > 0)
        RingGauge(
          fraction: envoyes / limite,
          center: '$envoyes',
          label: 'E-mails sur $limite par jour',
          color: couleur(_mailKind(b)),
        ),
      if (heures != null)
        RingGauge(
          fraction: heures / 36,
          center: '$heures h',
          label: 'Âge de la sauvegarde, 36 h au plus',
          color: couleur(_backupKind(snapshot)),
        ),
      if (venus != null && comptes != null && comptes > 0)
        RingGauge(
          fraction: venus / comptes,
          center: '$venus / $comptes',
          label: 'Comptes venus en 7 jours',
          color: NuitCouleurs.gagne,
        ),
    ];
    if (jauges.isEmpty) return const SizedBox.shrink();
    return NuitBulle(
      titre: 'Jauges',
      interieur: const EdgeInsets.fromLTRB(8, 12, 8, 14),
      child: LayoutBuilder(
        builder: (context, c) {
          final mini = 88 * MediaQuery.textScalerOf(context).scale(1);
          final n = (c.maxWidth ~/ mini).clamp(1, jauges.length);
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 12,
            children: [
              for (final j in jauges)
                SizedBox(width: (c.maxWidth - 6 * (n - 1)) / n - .01, child: j),
            ],
          );
        },
      ),
    );
  }
}
