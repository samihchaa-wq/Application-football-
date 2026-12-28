import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Marque l'alerte comme traitée : elle quitte la liste.
Future<void> resolvePlatformAlert(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  PlatformAlert alert,
) async {
  try {
    await container
        .read(platformBillingRepositoryProvider)
        .resolveAlert(alert.id);
    container.invalidate(platformAlertsProvider);
    messenger.showSnackBar(
      const SnackBar(content: Text('Alerte marquée comme traitée.')),
    );
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(humanizeError(error))));
  }
}
