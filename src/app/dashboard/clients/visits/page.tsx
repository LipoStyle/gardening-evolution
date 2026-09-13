"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import { supabase } from "@/lib/supabaseClient";
import "./Visits.css";

interface VisitRecord {
  id?: string;
  client_id: string;
  month: string;
  completed_dates: string[];
}

interface ClientSummary {
  id: string;
  name: string;
  surname: string;
  maxVisits: number;
}

const MONTH_NAMES = [
  "January",
  "February",
  "March",
  "April",
  "May",
  "June",
  "July",
  "August",
  "September",
  "October",
  "November",
  "December",
];

function getCurrentMonthLabel(): string {
  const today = new Date();
  return `${MONTH_NAMES[today.getMonth()]} ${today.getFullYear()}`;
}

export function VisitsContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<ClientSummary | null>(null);
  const [visits, setVisits] = useState<VisitRecord[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [updatingId, setUpdatingId] = useState<string | null>(null);

  const currentMonthLabel = getCurrentMonthLabel();

  const syncAndFetchVisits = useCallback(
    async (cId: string) => {
      // 1. Fetch existing visit records for client
      const { data: existingRecords, error } = await supabase
        .from("client_visits")
        .select("*")
        .eq("client_id", cId);

      if (error) {
        console.error("Error fetching client visits:", error.message);
        return [];
      }

      let currentVisits: VisitRecord[] = existingRecords || [];

      // Filter out potential duplicate months in memory
      const uniqueMap = new Map<string, VisitRecord>();
      currentVisits.forEach((v) => {
        const key = v.month.toLowerCase().trim();
        if (!uniqueMap.has(key)) {
          uniqueMap.set(key, v);
        }
      });
      currentVisits = Array.from(uniqueMap.values());

      // 2. Ensure current month record exists
      const existsCurrentMonth = currentVisits.some(
        (v) =>
          v.month.toLowerCase().trim() ===
          currentMonthLabel.toLowerCase().trim(),
      );

      if (!existsCurrentMonth) {
        const newVisitRecord = {
          client_id: cId,
          month: currentMonthLabel,
          completed_dates: [],
        };

        const { data: inserted, error: insertError } = await supabase
          .from("client_visits")
          .upsert(newVisitRecord, { onConflict: "client_id,month" })
          .select();

        if (!insertError && inserted && inserted.length > 0) {
          currentVisits.push(inserted[0]);
        }
      }

      // Sort descending by month/year
      currentVisits.sort((a, b) => {
        const parseDate = (mStr: string) => {
          const [m, y] = mStr.split(" ");
          return new Date(parseInt(y, 10), MONTH_NAMES.indexOf(m)).getTime();
        };
        return parseDate(b.month) - parseDate(a.month);
      });

      return currentVisits;
    },
    [currentMonthLabel],
  );

  useEffect(() => {
    async function loadData() {
      if (!clientId) {
        setLoading(false);
        return;
      }

      setLoading(true);

      // Fetch client info
      const { data: clientData, error: clientErr } = await supabase
        .from("clients")
        .select("id, name, surname, max_visits")
        .eq("id", clientId)
        .single();

      if (clientErr || !clientData) {
        console.error("Error loading client info:", clientErr?.message);
        setLoading(false);
        return;
      }

      setClient({
        id: clientData.id,
        name: clientData.name,
        surname: clientData.surname,
        maxVisits: clientData.max_visits || 4,
      });

      const visitList = await syncAndFetchVisits(clientId);
      setVisits(visitList);
      setLoading(false);
    }

    loadData();
  }, [clientId, syncAndFetchVisits]);

  const handleAddVisit = async (record: VisitRecord) => {
    if (!client || !record.id) return;

    const maxVisits = client.maxVisits;
    const completedDates = record.completed_dates || [];

    if (completedDates.length >= maxVisits) {
      alert("Maximum visits reached for this month!");
      return;
    }

    setUpdatingId(record.id);

    const today = new Date();
    const formattedDate = `${String(today.getDate()).padStart(2, "0")}/${String(
      today.getMonth() + 1,
    ).padStart(2, "0")}/${String(today.getFullYear()).slice(-2)}`;

    const newDates = [...completedDates, formattedDate];

    const { error } = await supabase
      .from("client_visits")
      .update({ completed_dates: newDates })
      .eq("id", record.id);

    setUpdatingId(null);

    if (error) {
      console.error("Error logging visit:", error.message);
      alert("Failed to log visit date.");
      return;
    }

    setVisits((prev) =>
      prev.map((v) =>
        v.id === record.id ? { ...v, completed_dates: newDates } : v,
      ),
    );
  };

  if (loading) {
    return (
      <div className="visits-container" style={{ padding: "2rem" }}>
        <p className="visits-loading">Loading visit history...</p>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="visits-container" style={{ padding: "2rem" }}>
        <p>Client visit records not found.</p>
        <button
          className="btn-back-minimal"
          onClick={() => router.push("/dashboard/clients")}
          style={{ marginTop: "1rem" }}
        >
          ← Back to Clients
        </button>
      </div>
    );
  }

  return (
    <div className="visits-container">
      <header className="visits-header">
        <button
          className="btn-back-minimal"
          onClick={() =>
            router.push(`/dashboard/clients/detail?id=${client.id}`)
          }
        >
          ← Back
        </button>
        <div>
          <h1 className="visits-title">Monthly Visits Tracker</h1>
          <p className="visits-subtitle">
            {client.name} {client.surname} (Target: {client.maxVisits}{" "}
            visits/month)
          </p>
        </div>
      </header>

      <main className="visits-content-grid">
        <div className="visits-card-panel">
          <h2 className="panel-section-title">Visit Log</h2>

          {visits.length > 0 ? (
            <div className="visits-list">
              {visits.map((record) => {
                const maxVisits = client.maxVisits;
                const completedDates = record.completed_dates || [];
                const count = completedDates.length;
                const percentage = Math.min(
                  Math.round((count / maxVisits) * 100),
                  100,
                );
                const isCurrentMonth =
                  record.month.toLowerCase().trim() ===
                  currentMonthLabel.toLowerCase().trim();

                return (
                  <div key={record.id || record.month} className="visit-row">
                    <div className="visit-row-top">
                      <div>
                        <span className="visit-month-name">{record.month}</span>
                        <span className="visit-count-sub">
                          {count} / {maxVisits} visits logged
                        </span>
                      </div>

                      {isCurrentMonth && (
                        <button
                          className="btn-log-visit"
                          disabled={
                            count >= maxVisits || updatingId === record.id
                          }
                          onClick={() => handleAddVisit(record)}
                        >
                          {updatingId === record.id
                            ? "Saving..."
                            : count >= maxVisits
                              ? "Target Reached"
                              : "+ Log Visit Today"}
                        </button>
                      )}
                    </div>

                    <div className="progress-bar-track">
                      <div
                        className="progress-bar-fill"
                        style={{ width: `${percentage}%` }}
                      ></div>
                    </div>

                    {completedDates.length > 0 && (
                      <div className="dates-chips-list">
                        {completedDates.map((dateStr, dIdx) => (
                          <span key={dIdx} className="date-chip">
                            ✓ {dateStr}
                          </span>
                        ))}
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          ) : (
            <p className="no-visits-text">No visit records found.</p>
          )}
        </div>
      </main>
    </div>
  );
}

export default function VisitsPage() {
  return (
    <Suspense
      fallback={<div className="visits-loading">Loading visits...</div>}
    >
      <VisitsContent />
    </Suspense>
  );
}
