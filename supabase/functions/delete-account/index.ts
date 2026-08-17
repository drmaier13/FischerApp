import { authenticatedUser } from "../_shared/supabase.ts";
import { corsHeaders, errorResponse, json } from "../_shared/http.ts";

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "Methode nicht erlaubt." }, 405);

  try {
    const { supabase, user } = await authenticatedUser(request);
    const body = await request.json().catch(() => ({}));
    if (body.confirmation !== "DELETE") {
      return json({ error: "Bitte bestätige die endgültige Kontolöschung." }, 422);
    }

    const { error } = await supabase.auth.admin.deleteUser(user.id);
    if (error) throw error;
    return json({ deleted: true });
  } catch (error) {
    const status = error instanceof Error && /anmelden|Anmeldung/.test(error.message) ? 401 : 500;
    return errorResponse(error, status);
  }
});
