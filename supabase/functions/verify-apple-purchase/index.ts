import { importPKCS8, SignJWT } from "npm:jose@6.1.0";
import { authenticatedUser } from "../_shared/supabase.ts";
import { corsHeaders, errorResponse, json } from "../_shared/http.ts";

const PRODUCT_ID = "de.angelschule.bayern.fischerpruefung.jahreszugang365";

function decodeJWS(jws: string) {
  const parts = jws.split(".");
  if (parts.length !== 3) throw new Error("Ungültige Apple-Transaktion.");
  const normalized = parts[1].replace(/-/g, "+").replace(/_/g, "/");
  const padded = normalized + "=".repeat((4 - normalized.length % 4) % 4);
  return JSON.parse(atob(padded));
}

async function appleToken() {
  const issuerId = Deno.env.get("APPLE_ISSUER_ID");
  const keyId = Deno.env.get("APPLE_KEY_ID");
  const bundleId = Deno.env.get("APPLE_BUNDLE_ID") || "de.angelschule.bayern.fischerpruefung";
  const privateKey = Deno.env.get("APPLE_PRIVATE_KEY")?.replace(/\\n/g, "\n");
  if (!issuerId || !keyId || !privateKey) throw new Error("Die Apple-Zahlungsprüfung ist noch nicht vollständig eingerichtet.");

  const key = await importPKCS8(privateKey, "ES256");
  const now = Math.floor(Date.now() / 1000);
  return new SignJWT({ bid: bundleId })
    .setProtectedHeader({ alg: "ES256", kid: keyId, typ: "JWT" })
    .setIssuer(issuerId)
    .setAudience("appstoreconnect-v1")
    .setIssuedAt(now)
    .setExpirationTime(now + 300)
    .sign(key);
}

async function fetchTransaction(transactionId: string, token: string) {
  const bases = ["https://api.storekit.itunes.apple.com", "https://api.storekit-sandbox.itunes.apple.com"];
  for (const base of bases) {
    const response = await fetch(`${base}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await response.json().catch(() => ({}));
    if (response.ok && data.signedTransactionInfo) return decodeJWS(data.signedTransactionInfo);
    if (response.status !== 404) throw new Error(data.errorMessage || "Apple konnte die Bestellung nicht bestätigen.");
  }
  throw new Error("Diese Apple-Bestellung wurde nicht gefunden.");
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "Methode nicht erlaubt." }, 405);

  try {
    const { supabase, user } = await authenticatedUser(request);
    const body = await request.json().catch(() => ({}));
    const clientTransaction = decodeJWS(String(body.signedTransaction || ""));
    const transactionId = String(clientTransaction.transactionId || "");
    if (!/^\d+$/.test(transactionId)) throw new Error("Ungültige Apple-Bestellnummer.");

    const transaction = await fetchTransaction(transactionId, await appleToken());
    const bundleId = Deno.env.get("APPLE_BUNDLE_ID") || "de.angelschule.bayern.fischerpruefung";
    if (transaction.bundleId !== bundleId || transaction.productId !== PRODUCT_ID) {
      throw new Error("Die Apple-Bestellung gehört nicht zu diesem Jahreszugang.");
    }
    if (transaction.revocationDate || transaction.inAppOwnershipType === "FAMILY_SHARED") {
      throw new Error("Dieser Apple-Kauf kann nicht für die Freischaltung verwendet werden.");
    }
    if (String(transaction.appAccountToken || "").toLowerCase() !== user.id.toLowerCase()) {
      throw new Error("Dieser Apple-Kauf gehört nicht zu diesem Lernkonto.");
    }

    const purchaseDate = Number(transaction.purchaseDate);
    if (!Number.isFinite(purchaseDate) || purchaseDate > Date.now() + 5 * 60 * 1000) {
      throw new Error("Apple hat kein gültiges Kaufdatum übermittelt.");
    }
    const expiresAt = new Date(purchaseDate + 365 * 24 * 60 * 60 * 1000);
    if (expiresAt.getTime() <= Date.now()) {
      throw new Error("Dieser Apple-Jahreszugang ist bereits abgelaufen.");
    }

    const { data, error } = await supabase.rpc("grant_user_access_until", {
      p_user_id: user.id,
      p_expires_at: expiresAt.toISOString(),
      p_access_type: "paid",
      p_source_reference: `apple:${transaction.transactionId}`,
      p_granted_by: "apple-app-store",
      p_note: "365-Tage-Zugang über Apple In-App Purchase",
    });
    if (error) throw error;
    return json({ confirmed: true, expiresAt: data, transactionId: transaction.transactionId });
  } catch (error) {
    const status = error instanceof Error && /anmelden|Anmeldung/.test(error.message) ? 401 : 400;
    return errorResponse(error, status);
  }
});
