import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/sign_out_confirmation.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/data/platform_repository.dart';
import 'package:petit_filet/features/profile/presentation/two_factor_page.dart';
import 'package:petit_filet/features/platform/data/platform_services_repository.dart';
import 'package:petit_filet/features/platform/presentation/cockpit_views.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_alerts_panel.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:petit_filet/features/platform/presentation/platform_cash_section.dart';
import 'package:petit_filet/features/platform/presentation/platform_settings_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'platform_control_nuit.dart';

const _servicesSection = 1;
const _clubsSection = 2;
const _risksSection = 3;
const _moreSection = 4;

/// Separate from the team shell: never changes team, role or JWT metadata.
class PlatformControlPage extends ConsumerStatefulWidget {
  const PlatformControlPage({super.key});

  @override
  ConsumerState<PlatformControlPage> createState() =>
      _PlatformControlPageState();
}

class _PlatformControlPageState extends ConsumerState<PlatformControlPage>
    with WidgetsBindingObserver {
  int _section = 0;
  String? _selectedTeamId;
  String? _serviceId;

  /// Page ouverte depuis « Plus » : `cash` ou `settings`.
  String? _morePage;
  PlatformClubFilter _filter = PlatformClubFilter.all;
  PlatformClubSort _sort = PlatformClubSort.nextDue;
  final _search = TextEditingController();
  bool _obscured = false;
  Timer? _refresh;

  /// Les pages d'avant, pour le retour.
  final _pile = <_Lieu>[];

  void _redessine(VoidCallback change) => setState(change);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRefresh();
  }

  void _startRefresh() {
    _refresh?.cancel();
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && !_obscured) {
        ref.invalidate(platformSnapshotProvider);
        ref.invalidate(platformServicesProvider);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do not keep showing a privileged snapshot after background/resume.
    final obscured = state != AppLifecycleState.resumed;
    if (!mounted) return;
    _refresh?.cancel();
    ref.invalidate(platformSnapshotProvider);
    ref.invalidate(platformServicesProvider);
    setState(() => _obscured = obscured);
    if (!obscured) _startRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _navigate(int index) => setState(() {
        _section = index;
        _selectedTeamId = null;
        _serviceId = null;
        _morePage = null;
      });

  void _openService(String id) => setState(() {
        _section = _servicesSection;
        _selectedTeamId = null;
        _morePage = null;
        _serviceId = id;
      });

  void _openMore(String page) => setState(() {
        _section = _moreSection;
        _selectedTeamId = null;
        _serviceId = null;
        _morePage = page;
      });

  void _openClubs(PlatformClubFilter filter, {PlatformClubSort? sort}) =>
      setState(() {
        _section = _clubsSection;
        _selectedTeamId = null;
        _filter = filter;
        if (sort != null) _sort = sort;
      });

  /// Fiche d'un club depuis la Caisse ou « À faire ».
  void _openClub(String id) => setState(() {
        _section = _clubsSection;
        _selectedTeamId = id;
      });

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final snapshotAsync = ref.watch(platformSnapshotProvider);
    // Les rubriques n'apparaissent qu'une fois l'accès confirmé par le
    // serveur : un compte refusé ne voyait pas les données, mais gardait la
    // barre « À faire / Clubs / Caisse / Réglages » sous le message de refus.
    final accessGranted = auth.hasSession &&
        !auth.isLoading &&
        snapshotAsync.hasValue &&
        snapshotAsync.error is! PlatformAccessDenied;
    return _nuit(auth, snapshotAsync, ouvert: accessGranted);
  }
}

/// Les clubs effacés dans moins de 90 jours.
List<PlatformTeam> _toDelete(PlatformSnapshot snapshot) => snapshot.teams
    .where(
      (team) =>
          team.deletionAt != null &&
          team.deletionAt!.isBefore(
            snapshot.fetchedAt.add(const Duration(days: 90)),
          ),
    )
    .toList();

/// Rouge : sauvegarde absente ou de plus de 36 h. Orange : un échec dans
/// l'heure, ou sauvegarde de plus de 30 h.
CockpitKind _healthKind(PlatformSnapshot snapshot) {
  final health = snapshot.health;
  if (health == null) return CockpitKind.unknown;
  final age = health.lastBackupAt == null
      ? null
      : snapshot.fetchedAt.difference(health.lastBackupAt!);
  if (age == null || age > const Duration(hours: 36)) return CockpitKind.bad;
  final failed = (health.failedJobs ?? 0) + (health.failedPush ?? 0);
  return failed > 0 || age > const Duration(hours: 30)
      ? CockpitKind.warn
      : CockpitKind.ok;
}

(String, CockpitKind) _clubState(PlatformTeam team) =>
    team.status == 'suspended'
        ? ('Suspendu', CockpitKind.bad)
        : team.isTrial
            ? ('Mois gratuit', CockpitKind.warn)
            : team.subscriptionStatus == 'active'
                ? ('Abonné', CockpitKind.ok)
                : (team.subscriptionLabel, CockpitKind.unknown);

String _euros(int? cents) => cents == null ? 'Non mesuré' : formatEuros(cents);
