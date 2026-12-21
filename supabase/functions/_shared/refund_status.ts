// Même barrière pour la réponse immédiate de Stripe et les événements signés.
// Un identifiant de remboursement atteste la demande, pas son succès.
export function refundState(status: unknown) {
  switch (status) {
    case "succeeded":
      return "confirmed";
    case "pending":
    case "requires_action":
      return "waiting";
    case "failed":
    case "canceled":
      return "rejected";
    default:
      return "unknown";
  }
}
