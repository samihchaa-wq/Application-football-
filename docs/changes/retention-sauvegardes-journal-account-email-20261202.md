# Sauvegardes, journal des tâches, e-mails de compte (audit performance du 02/12)

## Résultat attendu

- Coffre `sauvegardes` et copie externe : 7 quotidiennes, 4 hebdomadaires,
  3 mensuelles (avant : les 30 dernières, soit ~4 jours). La plus récente est
  toujours gardée, donc le test de restauration reste valable.
- Journal des tâches planifiées : 2 jours conservés (avant : 7).
- `account-email` ne plante plus (500) sur les envois demandés par la base
  (rappel d'abonnement, alerte éditeur, comptes inactifs) : le corps de la
  requête n'est plus lu deux fois.
