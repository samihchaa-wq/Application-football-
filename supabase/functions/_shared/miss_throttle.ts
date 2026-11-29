// Frein simple en mémoire contre les essais en rafale d'un même appelant.
//
// Chaque instance de fonction a sa propre mémoire : ce n'est pas un quota
// exact, seulement un garde-fou qui coupe un balayage automatique sans
// requête en base. Les quotas stricts passent par la base (inscription,
// e-mails).
export class MissThrottle {
  hits = new Map<string, { count: number; resetAt: number }>();
  max: number;
  windowMs: number;
  maxKeys: number;

  constructor(max: number, windowMs: number, maxKeys = 5_000) {
    this.max = max;
    this.windowMs = windowMs;
    this.maxKeys = maxKeys;
  }

  /** Vrai si la clé a déjà dépassé son quota dans la fenêtre en cours. */
  blocked(key: string, now = Date.now()): boolean {
    const entry = this.hits.get(key);
    return !!entry && entry.resetAt > now && entry.count >= this.max;
  }

  /** Compte un échec pour la clé. */
  record(key: string, now = Date.now()): void {
    const entry = this.hits.get(key);
    if (!entry || entry.resetAt <= now) {
      if (this.hits.size >= this.maxKeys) this.purge(now);
      if (this.hits.size >= this.maxKeys) this.hits.clear();
      this.hits.set(key, { count: 1, resetAt: now + this.windowMs });
      return;
    }
    entry.count += 1;
  }

  purge(now: number): void {
    for (const [key, entry] of this.hits) {
      if (entry.resetAt <= now) this.hits.delete(key);
    }
  }
}

export function callerAddress(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  return (
    req.headers.get("cf-connecting-ip")?.trim() ||
    forwarded ||
    req.headers.get("x-real-ip")?.trim() ||
    "unknown"
  ).slice(0, 128);
}
