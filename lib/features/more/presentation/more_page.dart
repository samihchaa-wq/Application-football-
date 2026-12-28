import 'dart:math' as math;

import 'package:petit_filet/features/unavailability/domain/player_unavailability.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/unavailability/data/player_unavailability_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/push/push_client.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/sign_out_confirmation.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/more/presentation/calendar_subscription_tile.dart';
import 'package:petit_filet/features/notifications/presentation/push_device_banner.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final isAdminView = ref.watch(isAdminViewProvider);
    final sportsEnabled = ref.watch(sportsManagementEnabledProvider);

    if (NouveauDesign.actif) {
      return _NuitParametres(
        profile: authState.profile,
        occupe: authState.isBusy,
        admin: isAdminView,
        sports: sportsEnabled,
      );
    }
    return Scaffold(
      appBar: PfAppBar(title: const Text('Paramètres')),
      // Marge de la charte (8 px) sur téléphone ; sur grand écran, la page
      // est centrée sur 760 px comme le calendrier, au lieu d'étirer chaque
      // ligne sur toute la largeur.
      body: LayoutBuilder(
        builder: (context, constraints) => ListView(
          padding: EdgeInsets.symmetric(
            horizontal: math.max(
              AppSpacing.screenGutter,
              (constraints.maxWidth - _maxContentWidth) / 2 +
                  AppSpacing.screenGutter,
            ),
            vertical: 16,
          ),
          children: [
            // La carte du compte remplace l'ancienne ligne « Profil » : on voit
            // tout de suite avec quel compte on est connecté.
            _ProfileHeaderCard(
              profile: authState.profile,
              onTap: () => context.push('/profile'),
            ),
            // L'historique des notifications s'ouvre depuis la cloche de
            // l'en-tête ; leurs réglages sont ici.
            const _SectionLabel('Mon compte'),
            _SettingsGroup(
              children: [
                // Masqué une fois l'appli ouverte depuis l'écran d'accueil.
                if (!pushAppInstalled())
                  _SettingsTile(
                    key: const Key('more-install-app'),
                    title: 'Installer l’appli sur mon téléphone',
                    onTap: () => showHomeScreenInstallGuide(context),
                  ),
                _SettingsTile(
                  title: 'Notifications',
                  onTap: () => context.push('/notification-settings'),
                ),
                const CalendarSubscriptionTile(),
                // Les admins ont leur Effectif modifiable plus bas.
                if (!isAdminView)
                  _SettingsTile(
                    title: 'Effectif',
                    onTap: () => context.push('/effectif'),
                  ),
                if (sportsEnabled) ...[
                  _SettingsTile(
                    title: 'Indisponibilité',
                    onTap: () => context.push('/unavailability'),
                  ),
                  _SettingsTile(
                    title: 'Liste d’attente',
                    onTap: () => context.push(
                      isAdminView ? '/admin/waitlist' : '/waitlist',
                    ),
                  ),
                ],
              ],
            ),
            if (isAdminView) ...[
              const _SectionLabel('Club · admin'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    title: 'Réglages du club',
                    onTap: () => context.push('/admin/club'),
                  ),
                  _SettingsTile(
                    title: 'Maillots',
                    onTap: () => context.push('/admin/club/maillots'),
                  ),
                  _SettingsTile(
                    title: 'Effectif',
                    onTap: () => context.push('/admin'),
                  ),
                  _SettingsTile(
                    title: 'Saison',
                    onTap: () => context.push('/admin/season'),
                  ),
                  _SettingsTile(
                    title: 'Ajouter des matchs passés',
                    onTap: () => context.push('/admin/history'),
                  ),
                  _SettingsTile(
                    title: 'Équipes et stades',
                    onTap: () => _openTeamsStadiums(
                      context,
                      ref,
                      '/admin/stadiums',
                    ),
                  ),
                  _SettingsTile(
                    title: 'Abonnement',
                    onTap: () => context.push('/admin/abonnement'),
                  ),
                  _SettingsTile(
                    title: 'Dépenses',
                    onTap: () => context.push('/admin/licence'),
                  ),
                ],
              ),
            ],
            // Textes légaux : pour tout le monde, à un endroit qu'on retrouve.
            const _SectionLabel('Informations légales'),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  title: 'Confidentialité',
                  onTap: () => context.push('/legal/confidentialite'),
                ),
                _SettingsTile(
                  title: 'Conditions d’utilisation',
                  onTap: () => context.push('/legal/cgu'),
                ),
                _SettingsTile(
                  title: 'Mentions légales',
                  onTap: () => context.push('/legal/mentions'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Aussi proposé dans le Profil : c'est ici qu'on le cherche d'abord.
            // Un vrai bouton (cible ≥ 48 px) : un lien rouge de 12 px était trop
            // discret pour une action aussi importante.
            OutlinedButton.icon(
              onPressed: authState.isBusy
                  ? null
                  : () => confirmAndSignOut(context, ref),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.error,
                side: BorderSide(color: AppTheme.error.withValues(alpha: .6)),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '${ClubIdentity.name} • version ${AppConfig.version}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NuitParametres extends ConsumerWidget {
  const _NuitParametres({
    required this.profile,
    required this.occupe,
    required this.admin,
    required this.sports,
  });

  final AuthProfile? profile;
  final bool occupe;
  final bool admin;
  final bool sports;

  /// La période en cours ou la prochaine, sans ouvrir la page.
  String? _absence(WidgetRef ref) {
    if (!sports) return null;
    final aujourdhui = DateUtils.dateOnly(ServerClock.now().toClub());
    final periodes =
        ref.watch(myUnavailabilitiesProvider).valueOrNull?.where((p) {
              return !p.endsOn.isBefore(aujourdhui);
            }).toList() ??
            [];
    if (periodes.isEmpty) return null;
    periodes.sort((a, b) => a.startsOn.compareTo(b.startsOn));
    final p = periodes.first;
    final t = formatUnavailabilityPeriod(p.startsOn, p.endsOn);
    return t[0].toUpperCase() + t.substring(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nomComplet = profile?.fullName.trim() ?? '';
    final identifiant = profile?.username?.trim() ?? '';
    final push = ref.watch(pushStatusProvider).valueOrNull;
    Widget ligne(
      IconData icone,
      String nom,
      String chemin, {
      String? dit,
      String? etat,
    }) =>
        NuitLigne(
          icone: icone,
          nom: nom,
          dit: dit,
          etat: etat,
          onTap: () => context.push(chemin),
        );

    return NuitPage(
      titre: 'Paramètres',
      enfants: [
        NuitBulle(
          child: NuitLigne(
            avant: PlayerAvatar(
              photoUrl: profile?.photoUrl,
              name: profile?.displayName ?? '',
              lastName: profile?.lastName,
              isGoalkeeper: profile?.isGoalkeeper == true,
              size: 48,
            ),
            nom: nomComplet.isEmpty ? 'Mon profil' : nomComplet,
            dit: [
              if (identifiant.isNotEmpty) '@$identifiant',
              if (profile != null) profile!.role.label,
            ].join(' · '),
            onTap: () => context.push('/profile'),
          ),
        ),
        NuitBulle(
          titre: 'Mon compte',
          child: NuitLignes([
            if (!pushAppInstalled())
              NuitLigne(
                key: const Key('more-install-app'),
                icone: NuitIcones.telephone,
                nom: 'Installer l’appli sur mon téléphone',
                onTap: () => showHomeScreenInstallGuide(context),
              ),
            ligne(
              NuitIcones.notifications,
              'Notifications',
              '/notification-settings',
              etat: push == null || !push.supported
                  ? null
                  : push.subscribed
                      ? 'Activées'
                      : 'Coupées',
            ),
            const CalendarSubscriptionTile(),
            // Les admins ont leur Effectif modifiable plus bas.
            if (!admin) ligne(NuitIcones.groupe, 'Effectif', '/effectif'),
            if (sports) ...[
              ligne(
                NuitIcones.absence,
                'Indisponibilité',
                '/unavailability',
                dit: _absence(ref),
              ),
              ligne(
                NuitIcones.hourglass,
                'Liste d’attente',
                admin ? '/admin/waitlist' : '/waitlist',
              ),
            ],
          ]),
        ),
        if (admin)
          ADroite(
              child: NuitBulle(
            titre: 'Club',
            droite: 'Admin',
            child: NuitLignes([
              ligne(NuitIcones.settings, 'Réglages du club', '/admin/club'),
              ligne(
                NuitIcones.maillot,
                'Identité et maillots',
                '/admin/club/maillots',
              ),
              ligne(NuitIcones.groupe, 'Effectif', '/admin'),
              ligne(
                NuitIcones.drapeau,
                'Saison et cérémonie',
                '/admin/season',
                etat: ref.watch(
                  matchesControllerProvider.select(
                    (s) => s.seasons
                        .where((x) => x['status'] == 'open')
                        .map((x) => x['name']?.toString())
                        .firstOrNull,
                  ),
                ),
              ),
              ligne(
                NuitIcones.journal,
                'Ajouter des matchs passés',
                '/admin/history',
              ),
              NuitLigne(
                icone: NuitIcones.stade,
                nom: 'Équipes et stades',
                onTap: () =>
                    _openTeamsStadiums(context, ref, '/admin/stadiums'),
              ),
              ligne(
                NuitIcones.facture,
                'Abonnement',
                '/admin/abonnement',
                etat: switch (ref.watch(
                  clubSubscriptionProvider.select((s) => s.valueOrNull?.state),
                )) {
                  null => null,
                  ClubSubscriptionState.trial ||
                  ClubSubscriptionState.trialEnding =>
                    'Essai',
                  ClubSubscriptionState.toPay ||
                  ClubSubscriptionState.pastDue =>
                    'À payer',
                  ClubSubscriptionState.active => 'Actif',
                  ClubSubscriptionState.canceled => 'Arrêté',
                },
              ),
              ligne(NuitIcones.depense, 'Dépenses', '/admin/licence'),
            ]),
          )),
        NuitBulle(
          titre: 'Informations légales',
          child: NuitLignes([
            ligne(
              NuitIcones.cadenas,
              'Politique de confidentialité',
              '/legal/confidentialite',
            ),
            ligne(
              NuitIcones.document,
              'Conditions générales d’utilisation',
              '/legal/cgu',
            ),
            ligne(NuitIcones.info, 'Mentions légales', '/legal/mentions'),
          ]),
        ),
        NuitBulle(
          interieur: const EdgeInsets.all(10),
          child: NuitBouton.noir(
            'Se déconnecter',
            icone: NuitIcones.sortie,
            onTap: occupe ? null : () => confirmAndSignOut(context, ref),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 2, 24, 16),
          child: Text(
            '${ClubIdentity.name}\nversion ${AppConfig.version}',
            textAlign: TextAlign.center,
            style: NuitTexte.petit.enGris,
          ),
        ),
      ],
    );
  }
}

/// Ouvre Équipes et stades, puis rafraîchit les cartes de
/// matchs au retour (un adversaire ou un stade a pu changer).
Future<void> _openTeamsStadiums(
  BuildContext context,
  WidgetRef ref,
  String location,
) async {
  await context.push(location);
  if (!context.mounted) return;
  try {
    await ref.read(matchesControllerProvider.notifier).load(
          allSeasons: true,
          forceRefresh: true,
        );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(humanizeError(error))),
    );
  }
}

/// Largeur maximale du contenu, alignée sur le calendrier.
const double _maxContentWidth = 760;

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({required this.profile, required this.onTap});

  final AuthProfile? profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final profile = this.profile;
    final fullName = profile?.fullName.trim() ?? '';
    final username = profile?.username?.trim() ?? '';
    final details = [
      if (username.isNotEmpty) '@$username',
      if (profile != null) profile.role.label,
    ].join(' · ');

    // Lue comme un seul bouton : nom, identifiant et rôle, puis l'action.
    return Card(
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          hint: 'Ouvrir le profil',
          child: InkWell(
            onTap: onTap,
            child: Padding(
              // Même retrait à droite que les lignes (ListTile), pour que les
              // chevrons de la page restent alignés.
              padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 24, 14),
              child: Row(
                children: [
                  // Les initiales répéteraient le nom lu juste après.
                  ExcludeSemantics(
                    child: PlayerAvatar(
                      photoUrl: profile?.photoUrl,
                      name: profile?.displayName ?? '',
                      lastName: profile?.lastName,
                      isGoalkeeper: profile?.isGoalkeeper == true,
                      size: 56,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName.isEmpty ? 'Mon profil' : fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            details,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTheme.textFaint),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          semanticsLabel: label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppTheme.textFaint,
                fontWeight: FontWeight.w400,
                letterSpacing: 1.2,
              ),
        ),
      ),
    );
  }
}

/// Une seule carte par groupe, lignes séparées par un filet fin.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < children.length; index += 1) ...[
            if (index > 0) const Divider(height: 1, indent: 16),
            children[index],
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    super.key,
    required this.title,
    required this.onTap,
  });

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
