"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { supabase } from "@/lib/supabaseClient";
import "../Clients.css";
import "./Remedies.css";

interface RemedyItem {
  id: string;
  client_id: string;
  name: string;
  status: "owned" | "needed";
  created_at?: string;
}

interface ClientSummary {
  id: string;
  name: string;
  surname: string;
}

function RemediesPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<ClientSummary | null>(null);
  const [remedies, setRemedies] = useState<RemedyItem[]>([]);
  const [remedyName, setRemedyName] = useState("");
  const [status, setStatus] = useState<"owned" | "needed">("owned");
  const [loading, setLoading] = useState<boolean>(true);
  const [adding, setAdding] = useState<boolean>(false);

  const fetchRemedies = useCallback(async (cId: string) => {
    const { data, error } = await supabase
      .from("client_remedies")
      .select("*")
      .eq("client_id", cId)
      .order("created_at", { ascending: false });

    if (error) {
      console.error("Error fetching remedies:", error.message);
      return [];
    }

    return (data || []).map((item) => ({
      id: item.id,
      client_id: item.client_id,
      name: item.name,
      status: item.status === "needed" ? "needed" : "owned",
    }));
  }, []);

  useEffect(() => {
    async function loadData() {
      if (!clientId) {
        setLoading(false);
        return;
      }

      setLoading(true);

      // 1. Fetch Client Info
      const { data: clientData, error: clientErr } = await supabase
        .from("clients")
        .select("id, name, surname")
        .eq("id", clientId)
        .single();

      if (clientErr || !clientData) {
        console.error("Error fetching client details:", clientErr?.message);
        setLoading(false);
        return;
      }

      setClient(clientData);

      // 2. Fetch Remedies
      const clientRemedies = await fetchRemedies(clientId);
      setRemedies(clientRemedies as RemedyItem[]);

      setLoading(false);
    }

    loadData();
  }, [clientId, fetchRemedies]);

  const handleAddRemedy = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!remedyName.trim() || !clientId) return;

    setAdding(true);

    const { data: inserted, error } = await supabase
      .from("client_remedies")
      .insert([
        {
          client_id: clientId,
          name: remedyName.trim(),
          status,
        },
      ])
      .select();

    setAdding(false);

    if (error) {
      console.error("Error adding remedy:", error.message);
      alert(`Failed to save remedy: ${error.message}`);
      return;
    }

    if (inserted && inserted.length > 0) {
      const added: RemedyItem = {
        id: inserted[0].id,
        client_id: inserted[0].client_id,
        name: inserted[0].name,
        status: inserted[0].status === "needed" ? "needed" : "owned",
      };

      setRemedies((prev) => [added, ...prev]);
      setRemedyName("");
    }
  };

  const handleRemove = async (id: string) => {
    const { error } = await supabase
      .from("client_remedies")
      .delete()
      .eq("id", id);

    if (error) {
      console.error("Error deleting remedy:", error.message);
      alert("Failed to delete remedy entry.");
      return;
    }

    setRemedies((prev) => prev.filter((r) => r.id !== id));
  };

  const handleToggleStatus = async (
    id: string,
    currentStatus: "owned" | "needed",
  ) => {
    const nextStatus: "owned" | "needed" =
      currentStatus === "owned" ? "needed" : "owned";

    // Optimistic UI update
    setRemedies((prev) =>
      prev.map((r) => (r.id === id ? { ...r, status: nextStatus } : r)),
    );

    const { error } = await supabase
      .from("client_remedies")
      .update({ status: nextStatus })
      .eq("id", id);

    if (error) {
      console.error("Error updating status:", error.message);
      // Revert if error occurs
      setRemedies((prev) =>
        prev.map((r) => (r.id === id ? { ...r, status: currentStatus } : r)),
      );
      alert("Failed to update status.");
    }
  };

  if (loading) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main remedies-page-wrapper">
          <p className="jobs-empty-text">Loading remedies...</p>
        </main>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main remedies-page-wrapper">
          <p style={{ color: "#f87171" }}>Client not found.</p>
          <button
            className="btn-clients-action btn-clients-back"
            onClick={() => router.push("/dashboard/clients")}
            style={{ marginTop: "1rem" }}
          >
            ← Back to Clients
          </button>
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
            onClick={() =>
              router.push(`/dashboard/clients/detail?id=${client.id}`)
            }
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
            <button
              type="submit"
              disabled={adding}
              className="remedies-btn-add"
            >
              {adding ? "Adding..." : "+ Add"}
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
                    onClick={() => handleToggleStatus(r.id, r.status)}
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
