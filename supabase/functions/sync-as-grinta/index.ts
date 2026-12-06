// Point d'entrée de la copie AS Grinta : la logique est dans handler.ts.
import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { handleSync } from "./handler.ts";

// Empreinte du jeton que seule la planification interne connaît (pas le
// jeton lui-même). Le jeton, aléatoire de 256 bits, est rangé dans le coffre
// de la base (vault, « sync_as_grinta_token ») et lu à chaque appel par la
// tâche planifiée : il n'est écrit nulle part ailleurs. Renouvelé le
// 01/12/2026 (audit S01). Gardée dans ce fichier : c'est le seul chemin
// autorisé par l'exception de .gitleaks.toml.
const TOKEN_SHA256 = "7fc277b1ad1e5943b1770cf3d661a679376659bab98a88d0d34ab6fb32f43890";

Deno.serve((req: Request) => handleSync(req, { tokenSha256: TOKEN_SHA256 }));
