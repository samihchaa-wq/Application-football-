// Les dépendances réelles sont branchées ici ; le même handler est testé
// sans compte, sans base et sans appel à Stripe.
import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { withCors } from "../_shared/cors.ts";
import { createClient } from "jsr:@supabase/supabase-js@2.95.0";
import { createStripeCheckoutHandler } from "./handler.ts";

Deno.serve(withCors(createStripeCheckoutHandler({
  createClient,
  getEnv: (name) => Deno.env.get(name),
  fetch,
}})));
