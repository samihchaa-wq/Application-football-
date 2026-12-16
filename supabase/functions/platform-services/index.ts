import "jsr:@supabase/functions-js@2.95.0/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2.95.0";
import { createPlatformServicesHandler } from "./handler.ts";

Deno.serve(createPlatformServicesHandler({
  createClient,
  getEnv: (name) => Deno.env.get(name),
  fetch,
}));
