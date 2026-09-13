"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { MOCK_CLIENTS, RemedyItem } from "@/data/clients";
import "../Clients.css";
import "./Remedies.css";

function RemediesPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  // 1. Find the specific client by ID
  const client = MOCK_CLIENTS.find((c) => c.id === clientId);

  // 2. Initialize state with THIS client's remedies
  const [remedies, setRemedies] = useState<RemedyItem[]>(
    client?.remedies || [],
  );
  const [remedyName, setRemedyName] = useState("");
  const [status, setStatus] = useState<"owned" | "needed">("owned");

  // Keep state in sync if client changes
  useEffect(() => {
    if (client) {
      setRemedies(client.remedies || []);
    }
  }, [client]);

  const handleAddRemedy = (e: React.FormEvent) => {
    e.preventDefault();
    if (!remedyName.trim() || !client) return;

    const newRemedy: RemedyItem = {
      id: `remedy-${Date.now()}`,
      name: remedyName.trim(),
      status,
    };

    const updated = [...remedies, newRemedy];

    // Update React local state
    setRemedies(updated);

    // Bind directly to the client object in memory
    client.remedies = updated;

    setRemedyName("");
  };

  const handleRemove = (id: string) => {
    if (!client) return;

    const updated = remedies.filter((r) => r.id !== id);

    setRemedies(updated);
    client.remedies = updated;
  };

  const handleToggleStatus = (id: string) => {
    if (!client) return;

    const updated: RemedyItem[] = remedies.map((r) => {
      if (r.id === id) {
        const nextStatus: "owned" | "needed" =
          r.status === "owned" ? "needed" : "owned";
        return { ...r, status: nextStatus };
      }
      return r;
    });

    setRemedies(updated);
    client.remedies = updated;
  };

  if (!client) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main remedies-page-wrapper">
          <p style={{ color: "#f87171" }}>Client not found.</p>
        </main>
      </div>
    );
  }

  return (
    <div className="clients-container">
      <DashboardHeader />
      <main className="clients-main remedies-page-wrapper">
        <div className="clients-header-section">
          <button
            className="btn-clients-action btn-clients-back"
            onClick={() => router.back()}
          >
            ← Back to Client
          </button>
          <h1 className="clients-title">
            🧪 Property Remedies: {client.name} {client.surname}
          </h1>
        </div>

        <div className="remedies-card-panel">
          <h3 className="remedies-card-title">
            Record Remedy / Chemical Treatment
          </h3>
          <form onSubmit={handleAddRemedy} className="remedies-form">
            <input
              type="text"
              placeholder="e.g., Iron Chelates, Copper Fungicide..."
              value={remedyName}
              onChange={(e) => setRemedyName(e.target.value)}
              className="remedies-input"
              required
            />
            <select
              value={status}
              onChange={(e) => setStatus(e.target.value as "owned" | "needed")}
              className="remedies-select"
            >
              <option value="owned">On Site (Owned)</option>
              <option value="needed">Needs Purchase</option>
            </select>
            <button type="submit" className="remedies-btn-add">
              + Add
            </button>
          </form>
        </div>

        <div className="remedies-list">
          {remedies.length === 0 ? (
            <p className="jobs-empty-text">
              No remedies listed for this client.
            </p>
          ) : (
            remedies.map((r) => (
              <div key={r.id} className="remedies-item">
                <span className="remedies-item-name">{r.name}</span>
                <div className="remedies-actions">
                  <span
                    className={`badge-status ${r.status}`}
                    onClick={() => handleToggleStatus(r.id)}
                    style={{ cursor: "pointer" }}
                    title="Click to toggle status"
                  >
                    {r.status === "owned" ? "ON SITE" : "TO BUY"}
                  </span>
                  <button
                    onClick={() => handleRemove(r.id)}
                    className="remedies-btn-delete"
                  >
                    ✕
                  </button>
                </div>
              </div>
            ))
          )}
        </div>
      </main>
    </div>
  );
}

export default function RemediesPage() {
  return (
    <Suspense fallback={<div>Loading remedies...</div>}>
      <RemediesPageContent />
    </Suspense>
  );
}
