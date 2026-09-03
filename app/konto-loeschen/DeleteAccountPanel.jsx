"use client";

import { useState } from "react";
import { currentAccount, deleteCurrentAccount } from "@/lib/local-account";

export function DeleteAccountPanel() {
  const [confirmed, setConfirmed] = useState(false);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");

  async function removeAccount() {
    setError("");
    setMessage("");
    setBusy(true);
    try {
      const account = await currentAccount();
      if (!account) throw new Error("Bitte melde dich zuerst mit dem zu löschenden Lernkonto an.");
      await deleteCurrentAccount();
      setMessage("Dein Lernkonto und dein persönlicher Lernstand wurden gelöscht.");
      setConfirmed(false);
    } catch (caught) {
      setError(caught.message || "Das Lernkonto konnte gerade nicht gelöscht werden.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="delete-account-panel">
      <h2>Konto direkt löschen</h2>
      <p>Wenn du in deinem Lernkonto angemeldet bist, kannst du die vollständige Löschung hier unmittelbar veranlassen. Gesetzlich aufzubewahrende Zahlungsbelege bleiben davon unberührt.</p>
      <label className="legal-consent">
        <input type="checkbox" checked={confirmed} onChange={(event) => setConfirmed(event.target.checked)} />
        <span>Ich verstehe, dass mein Lernkonto, mein Lernstand, meine Merkliste und meine Prüfungsergebnisse unwiderruflich gelöscht werden.</span>
      </label>
      <button className="secondary-button" type="button" disabled={!confirmed || busy} onClick={removeAccount}>
        {busy ? "Konto wird gelöscht …" : "Lernkonto endgültig löschen"}
      </button>
      {message && <div className="form-notice" role="status">{message}</div>}
      {error && <div className="form-error" role="alert">{error}</div>}
    </section>
  );
}
