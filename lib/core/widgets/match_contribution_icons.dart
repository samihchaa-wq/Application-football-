import 'package:flutter/material.dart';

/// Crampon d'une passe décisive : emoji 👟.
class AssistBootIcon extends StatelessWidget {
  const AssistBootIcon({super.key, this.size = 13});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        child: Text(
          '👟',
          style: const TextStyle(height: 1),
        ),
      ),
    );
  }
}
