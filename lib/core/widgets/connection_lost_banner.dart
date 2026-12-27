import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_status_banner.dart';

/// Bandeau « Connexion perdue », en haut de tous les écrans.
///
/// « Réessayer » vérifie vraiment internet : le bandeau reste, et le dit, tant
/// que rien ne répond. Avant, l'appui le faisait disparaître pendant une
/// vingtaine de secondes même sans réseau.
class ConnectionLostBanner extends StatefulWidget {
  const ConnectionLostBanner({super.key, required this.onRetry});

  /// Vrai si internet répond de nouveau.
  final Future<bool> Function() onRetry;

  @override
  State<ConnectionLostBanner> createState() => _ConnectionLostBannerState();
}

class _ConnectionLostBannerState extends State<ConnectionLostBanner> {
  bool _checking = false;
  bool _stillLost = false;

  Future<void> _retry() async {
    setState(() => _checking = true);
    final online = await widget.onRetry();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _stillLost = !online;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Material(
        color: NuitCouleurs.sol,
        child: SafeArea(
          bottom: false,
          child: NuitAvis(
            dehors: const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              NuitMesures.espace,
              NuitMesures.espace,
              0,
            ),
            icone: NuitIcones.sansReseau,
            titre: 'Connexion perdue',
            texte: _stillLost
                ? 'Toujours pas de réseau. Tout se rechargera à son retour.'
                : 'Les données affichées peuvent être obsolètes.',
            bouton: NuitBouton.noir(
              _checking ? 'Essai…' : 'Réessayer',
              large: false,
              haut: 46,
              marge: 17,
              occupe: _checking,
              onTap: _retry,
            ),
          ),
        ),
      );
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: PfStatusBanner(
            title: 'Connexion perdue',
            message: _stillLost
                ? 'Toujours pas de réseau. Tout se rechargera à son retour.'
                : 'Les données affichées peuvent être obsolètes.',
            tone: PfStatusTone.warning,
            compact: true,
            action: TextButton(
              onPressed: _checking ? null : _retry,
              child: Text(_checking ? 'Essai…' : 'Réessayer'),
            ),
          ),
        ),
      ),
    );
  }
}
