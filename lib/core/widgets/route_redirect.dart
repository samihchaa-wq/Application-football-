import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Remplace la page affichée par [location], sans rien montrer entre-temps.
class RouteRedirect extends StatefulWidget {
  const RouteRedirect(this.location, {super.key});

  final String location;

  @override
  State<RouteRedirect> createState() => _RouteRedirectState();
}

class _RouteRedirectState extends State<RouteRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(widget.location);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
