// Les dépendances réelles sont branchées ici ; le même handler est testé
// sans compte et sans base.
import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2.95.0";
import { withCors } from "../_shared/cors.ts";
import { createClaimClubHandler } from "./handler.ts";

Deno.serve(withCors(createClaimClubHandler({
  createClient,
  getEnv: (name) => Deno.env.get(name),
})));
