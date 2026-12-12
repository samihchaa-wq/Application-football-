import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Petit champ numérique en ligne pour un réglage chiffré : on tape la
/// valeur, elle est enregistrée à la validation ou quand on quitte le champ.
/// Une valeur hors bornes est ramenée à la borne la plus proche.
class ClubNumberField extends StatefulWidget {
  const ClubNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  /// Nom du réglage, annoncé par les lecteurs d'écran.
  final String label;
  final int value;
  final int min;
  final int max;

  /// Unité affichée après le chiffre (« min », « h », « jours »…).
  final String unit;

  /// `null` : champ grisé (réglage verrouillé ou en cours d'envoi).
  final ValueChanged<int>? onChanged;

  @override
  State<ClubNumberField> createState() => _ClubNumberFieldState();
}

class _ClubNumberFieldState extends State<ClubNumberField> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.value}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(ClubNumberField old) {
    super.didUpdateWidget(old);
    // Valeur changée de l'extérieur (relue du serveur) : on la reprend, sauf
    // si la personne est en train de taper.
    if (old.value != widget.value && !_focus.hasFocus) {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    final next = (parsed ?? widget.value).clamp(widget.min, widget.max);
    _controller.text = '$next';
    if (next != widget.value) widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          enabled: widget.onChanged != null,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.end,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter('${widget.max}'.length),
          ],
          onSubmitted: (_) => _commit(),
          decoration: InputDecoration(
            isDense: true,
            // L'unité dans un bloc à part, avec un espace : « 180jours »
            // collait le texte au chiffre et rognait le nombre.
            suffix: widget.unit.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(widget.unit),
                  ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
      ),
    );
  }
}
