import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Où en est l'abonnement du club, du point de vue de son administrateur.
enum ClubSubscriptionState {
  /// Essai gratuit en cours, plus de 7 jours restants.
  trial,

  /// Moins de 7 jours d'essai : il est temps de s'abonner.
  trialEnding,

  /// Essai terminé sans abonnement.
  toPay,
  active,

  /// Paiement à régulariser (noté par l'éditeur).
  pastDue,
  canceled;

  static ClubSubscriptionState parse(Object? value) => switch (value) {
        'trial' => trial,
        'trial_ending' => trialEnding,
        'to_pay' => toPay,
        'active' => active,
        'past_due' => pastDue,
        'canceled' => canceled,
        _ => trial,
      };

  /// Vrai quand l'administrateur doit agir.
  bool get needsAttention =>
      this == trialEnding || this == toPay || this == pastDue;
}

class ClubSubscription {
  const ClubSubscription({
    required this.state,
    required this.trialEndsAt,
    required this.trialDaysLeft,
    required this.currentPeriodEnd,
    required this.billablePlayers,
    required this.basePriceCents,
    required this.yearlyAmountCents,
    this.suspensionOn,
    this.invoiceNeedsAddress = false,
    this.lastPaidCheckoutId,
  });

  factory ClubSubscription.fromJson(Map<String, dynamic> json) {
    DateTime? date(Object? value) =>
        value is String ? DateTime.tryParse(value)?.toClub() : null;
    int number(Object? value) => value is num ? value.toInt() : 0;
    return ClubSubscription(
      state: ClubSubscriptionState.parse(json['state']),
      trialEndsAt: date(json['trial_ends_at']),
      trialDaysLeft: number(json['trial_days_left']),
      currentPeriodEnd: date(json['current_period_end']),
      billablePlayers: number(json['billable_players']),
      basePriceCents: number(json['base_price_cents']),
      yearlyAmountCents: number(json['yearly_amount_cents']),
      suspensionOn: date(json['suspension_on']),
      invoiceNeedsAddress: json['invoice_needs_address'] == true,
      lastPaidCheckoutId: json['last_paid_checkout_id'] as String?,
    );
  }

  final ClubSubscriptionState state;
  final DateTime? trialEndsAt;
  final int trialDaysLeft;
  final DateTime? currentPeriodEnd;
  final int billablePlayers;
  final int basePriceCents;
  final int yearlyAmountCents;

  /// Date à partir de laquelle le club sera suspendu sans paiement : la fin
  /// de l'essai ou de l'année payée. Null si rien n'est dû.
  final DateTime? suspensionOn;

  /// Un paiement est enregistré, mais sa facture attend l'adresse du club.
  final bool invoiceNeedsAddress;

  /// Référence interne du dernier paiement par carte confirmé pour ce club.
  final String? lastPaidCheckoutId;

  bool confirmsCheckout(String? id) =>
      id != null && id.isNotEmpty && id == lastPaidCheckoutId;

  /// Abonnement payé qui arrive à échéance dans moins de 30 jours.
  bool renewalDueBy(DateTime now) =>
      state == ClubSubscriptionState.active &&
      currentPeriodEnd != null &&
      currentPeriodEnd!.difference(now).inDays < 30;

  /// L'année payée est finie : l'accès ne tient plus que quelques jours.
  bool expiredBy(DateTime now) =>
      state == ClubSubscriptionState.active &&
      currentPeriodEnd != null &&
      !now.isBefore(currentPeriodEnd!);
}

/// L'accès du club à l'appli, vu par chacun de ses membres.
class ClubAccess {
  const ClubAccess({this.suspended = false, this.unpaid = false});

  factory ClubAccess.fromJson(Map<String, dynamic> json) => ClubAccess(
        suspended: json['status'] == 'suspended',
        unpaid: json['reason'] == 'unpaid',
      );

  /// Accès fermé : un écran d'explication remplace l'appli.
  final bool suspended;

  /// Fermé faute de paiement : payer rouvre le club. Faux quand l'éditeur l'a
  /// fermé à la main : un paiement n'y changerait rien.
  final bool unpaid;
}

/// Espace de fichiers occupé par le club et son quota.
class ClubStorageUsage {
  const ClubStorageUsage({required this.usedBytes, required this.quotaBytes});

  factory ClubStorageUsage.fromJson(Map<String, dynamic> json) =>
      ClubStorageUsage(
        usedBytes: (json['used_bytes'] as num?)?.toInt() ?? 0,
        quotaBytes: (json['quota_bytes'] as num?)?.toInt() ?? 0,
      );

  final int usedBytes;
  final int quotaBytes;

  double get ratio =>
      quotaBytes <= 0 ? 1 : (usedBytes / quotaBytes).clamp(0, 1).toDouble();
}

/// Montant en euros, à la française : « 1 250 € » ou « 12,50 € ».
String formatEuros(int cents) {
  final euros = cents ~/ 100;
  final rest = cents % 100;
  final digits = euros.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(digits[i]);
  }
  return rest == 0
      ? '$grouped €'
      : '$grouped,${rest.toString().padLeft(2, '0')} €';
}

/// Date d'échéance : « 21/01/2027 ».
String formatDay(DateTime date) {
  final local = date.toClub();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year}';
}

/// Taille de fichiers lisible : « 12 Mo », « 1,5 Go ».
String formatBytes(int bytes) {
  const mega = 1024 * 1024;
  const giga = 1024 * mega;
  if (bytes >= giga) {
    final value = (bytes / giga * 10).round() / 10;
    return '${value.toString().replaceAll('.', ',')} Go';
  }
  return '${(bytes / mega).ceil()} Mo';
}

class ClubSubscriptionRepository {
  ClubSubscriptionRepository(this._client);

  final SupabaseClient _client;

  /// Réservé aux administrateurs du club.
  Future<ClubSubscription?> fetchSubscription() async {
    final result = await _client.rpc('admin_get_club_subscription');
    if (result is! Map) return null;
    return ClubSubscription.fromJson(Map<String, dynamic>.from(result));
  }

  /// Réservé aux administrateurs du club.
  Future<ClubStorageUsage?> fetchStorageUsage() async {
    final result = await _client.rpc('admin_get_club_storage_usage');
    if (result is! Map) return null;
    return ClubStorageUsage.fromJson(Map<String, dynamic>.from(result));
  }

  /// Ouvre un paiement par carte (Stripe) et renvoie l'adresse de la page de
  /// paiement. Le montant est calculé et figé par le serveur. Réservé aux administrateurs du club.
  Future<Uri> startCardPayment() async {
    final FunctionResponse response;
    try {
      response = await _client.functions.invoke('stripe-checkout');
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(
        error,
        fallback: 'Le paiement par carte est indisponible pour le moment.',
      );
    }
    final data = response.data;
    final url = data is Map ? Uri.tryParse('${data['url'] ?? ''}') : null;
    if (url == null || url.scheme != 'https') {
      throw UserFacingError(
        'Le paiement par carte est indisponible pour le moment.',
      );
    }
    return url;
  }

  /// État du club du compte connecté, lisible même quand il est suspendu.
  Future<ClubAccess> fetchMyClubAccess() async {
    final result = await _client.rpc('get_my_club_access');
    return result is Map
        ? ClubAccess.fromJson(Map<String, dynamic>.from(result))
        : const ClubAccess();
  }
}

final clubSubscriptionRepositoryProvider =
    Provider<ClubSubscriptionRepository>((ref) {
  return ClubSubscriptionRepository(ref.watch(supabaseClientProvider));
});

final clubSubscriptionProvider =
    FutureProvider.autoDispose<ClubSubscription?>((ref) {
  return ref.watch(clubSubscriptionRepositoryProvider).fetchSubscription();
});

final clubStorageUsageProvider =
    FutureProvider.autoDispose<ClubStorageUsage?>((ref) {
  return ref.watch(clubSubscriptionRepositoryProvider).fetchStorageUsage();
});

/// État du club du compte connecté. En cas d'erreur, le club est considéré
/// comme ouvert : un souci réseau ne doit jamais afficher l'écran de club
/// suspendu par erreur. L'état est relu à chaque changement de compte :
/// sinon « Accès suspendu » resterait collé au compte suivant du même appareil.
final myClubAccessProvider = FutureProvider<ClubAccess>((ref) {
  ref.watch(clubSessionIdentityProvider);
  return ref.watch(clubSubscriptionRepositoryProvider).fetchMyClubAccess();
});
