/// État en direct des services tiers (Brevo, Cloudflare, GitHub, Stripe,
/// site, nom de domaine), lu par la fonction serveur `platform-services`.
///
/// Une valeur absente reste `null` : l'écran affiche « Non relié » ou
/// « Non mesuré », jamais zéro.
enum ServiceStatus { ok, notConfigured, error }

class ServiceReport {
  const ServiceReport({
    required this.status,
    this.message,
    this.data = const {},
  });

  /// Service qui n'a pas répondu (ou fonction serveur injoignable).
  const ServiceReport.unavailable()
      : status = ServiceStatus.error,
        message = 'Indisponible',
        data = const {};

  factory ServiceReport.fromJson(Object? json) {
    if (json is! Map) return const ServiceReport.unavailable();
    final status = switch (json['status']) {
      'ok' => ServiceStatus.ok,
      'not_configured' => ServiceStatus.notConfigured,
      _ => ServiceStatus.error,
    };
    final data = json['data'];
    return ServiceReport(
      status: status,
      message: json['message'] as String?,
      data: data is Map ? Map<String, dynamic>.from(data) : const {},
    );
  }

  final ServiceStatus status;
  final String? message;
  final Map<String, dynamic> data;

  bool get isOk => status == ServiceStatus.ok;
  bool get isNotConfigured => status == ServiceStatus.notConfigured;

  int? intValue(String key) {
    final value = data[key];
    return value is num ? value.toInt() : null;
  }

  String? text(String key) {
    final value = data[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  bool? flag(String key) {
    final value = data[key];
    return value is bool ? value : null;
  }

  DateTime? date(String key) {
    final value = text(key);
    return value == null ? null : DateTime.tryParse(value);
  }

  List<Map<String, dynamic>>? rows(String key) {
    final value = data[key];
    if (value is! List) return null;
    return [
      for (final row in value)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  /// Texte à montrer quand la valeur n'est pas lisible.
  String get unavailableLabel => isNotConfigured ? 'Non relié' : 'Indisponible';
}

class PlatformServices {
  const PlatformServices({required this.fetchedAt, required this.reports});

  factory PlatformServices.fromJson(Map<String, dynamic> json) {
    final fetchedAt = DateTime.tryParse('${json['fetched_at']}');
    if (fetchedAt == null) {
      throw const FormatException('Services response has no date');
    }
    final services = json['services'];
    return PlatformServices(
      fetchedAt: fetchedAt,
      reports: {
        if (services is Map)
          for (final entry in services.entries)
            '${entry.key}': ServiceReport.fromJson(entry.value),
      },
    );
  }

  final DateTime fetchedAt;
  final Map<String, ServiceReport> reports;

  ServiceReport report(String name) =>
      reports[name] ?? const ServiceReport.unavailable();
}
