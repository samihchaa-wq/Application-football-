import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Message vide, informatif, positif ou d'erreur cohérent dans l'application.
class PfEmptyState extends StatelessWidget {
  const PfEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.compact = false,
    this.tone = PfEmptyTone.neutral,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool compact;
  final PfEmptyTone tone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: NuitSeule(
        icone: tone == PfEmptyTone.alert ? NuitIcones.erreur : icon,
        titre: title,
        texte: (message?.trim().isEmpty ?? true) ? null : message,
        bouton: action,
      ),
    );
  }
}

enum PfEmptyTone { neutral, success, warning, alert }
