part of 'admin_page.dart';

class _PendingProfileActions extends StatelessWidget {
  const _PendingProfileActions({
    required this.profile,
    required this.onValidate,
    required this.onReject,
  });

  final AdminProfileItem profile;
  final VoidCallback onValidate;
  final VoidCallback onReject;

  String get _name {
    final full = profile.fullName.trim();
    return full.isEmpty ? profile.username : full;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Le nom dans le libellé lu : avec plusieurs demandes, « Valider ce
        // compte » seul ne disait pas lequel.
        FilledButton(
          onPressed: onValidate,
          child: Text(
            'Valider ce compte',
            semanticsLabel: 'Valider le compte de $_name',
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: onReject,
          child: Text(
            'Refuser et supprimer',
            semanticsLabel: 'Refuser et supprimer le compte de $_name',
          ),
        ),
      ],
    );
  }
}
