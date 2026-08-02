import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "jsr:@supabase/server@^1";

const SESSION_PATTERN = /^cs_(?:test_|live_)?[A-Za-z0-9]+$/;
const ATTEMPT_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export default {
  fetch: withSupabase({ auth: "user" }, async (request, context) => {
    try {
      const userId = context.userClaims?.sub;
      const supabase = context.supabaseAdmin;
      const stripeSecret = Deno.env.get("STRIPE_SECRET_KEY");

      if (!userId) {
        return Response.json({ error: "Bitte zuerst anmelden." }, { status: 401 });
      }
      if (!stripeSecret) {
        return Response.json({ error: "Die Zahlungsprüfung ist gerade nicht verfügbar." }, { status: 503 });
      }

      const payload: any = await request.json().catch(() => ({}));
      let sessionId = SESSION_PATTERN.test(String(payload.sessionId || ""))
        ? String(payload.sessionId)
        : null;

      if (!sessionId && ATTEMPT_PATTERN.test(String(payload.checkoutAttemptId || ""))) {
        const { data, error } = await supabase
          .from("payment_orders")
          .select("stripe_checkout_session_id")
          .eq("user_id", userId)
          .eq("checkout_attempt_id", String(payload.checkoutAttemptId))
          .maybeSingle();
        if (error) throw error;
        sessionId = data?.stripe_checkout_session_id || null;
      }

      if (!sessionId) {
        const { data, error } = await supabase
          .from("payment_orders")
          .select("stripe_checkout_session_id")
          .eq("user_id", userId)
          .order("created_at", { ascending: false })
          .limit(1)
          .maybeSingle();
        if (error) throw error;
        sessionId = data?.stripe_checkout_session_id || null;
      }

      if (!sessionId) {
        return Response.json({ confirmed: false, reason: "not_found" });
      }

      const stripeResponse = await fetch(
        "https://api.stripe.com/v1/checkout/sessions/" + encodeURIComponent(sessionId),
        { headers: { Authorization: "Bearer " + stripeSecret } },
      );
      const session: any = await stripeResponse.json();
      if (!stripeResponse.ok) {
        console.error("Stripe-Sitzung konnte nicht geprüft werden:", session?.error?.message || stripeResponse.status);
        return Response.json({ error: "Die Zahlung konnte gerade nicht geprüft werden." }, { status: 502 });
      }

      const sessionUserId = session?.metadata?.supabase_user_id || session?.client_reference_id;
      if (sessionUserId !== userId) {
        return Response.json({ error: "Diese Bestellung gehört nicht zum angemeldeten Konto." }, { status: 403 });
      }
      if (session.payment_status !== "paid") {
        return Response.json({ confirmed: false, reason: session.payment_status || "unpaid" });
      }

      const { data: expiresAt, error: grantError } = await supabase.rpc("grant_user_access", {
        p_user_id: userId,
        p_duration_days: 365,
        p_access_type: "paid",
        p_source_reference: session.id,
        p_granted_by: "stripe-reconciliation",
        p_note: "Jahreszugang über serverseitig bestätigten Stripe Checkout",
      });
      if (grantError) throw grantError;

      const { error: orderError } = await supabase.from("payment_orders").upsert({
        user_id: userId,
        checkout_attempt_id: session.metadata?.checkout_attempt_id || null,
        stripe_checkout_session_id: session.id,
        stripe_customer_id: typeof session.customer === "string" ? session.customer : null,
        stripe_payment_intent_id: typeof session.payment_intent === "string" ? session.payment_intent : null,
        stripe_invoice_id: typeof session.invoice === "string" ? session.invoice : null,
        amount_total: session.amount_total,
        currency: session.currency,
        payment_status: "paid",
        consent_terms_version: session.metadata?.terms_version || null,
        consent_accepted_at: session.metadata?.consent_accepted_at || null,
        paid_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      }, { onConflict: "stripe_checkout_session_id" });
      if (orderError) throw orderError;

      return Response.json({ confirmed: true, expiresAt });
    } catch (error) {
      console.error(error);
      return Response.json(
        { error: error instanceof Error ? error.message : "Die Anfrage konnte nicht verarbeitet werden." },
        { status: 500 },
      );
    }
  }),
};
