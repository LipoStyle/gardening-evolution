"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect } from "react";
import { MOCK_CLIENTS, VisitRecord, Client } from "@/data/clients";
import "./Visits.css";

function getCurrentMonthLabel(): string {
  const today = new Date();
  const monthNames = [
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
  return `${monthNames[today.getMonth()]} ${today.getFullYear()}`;
}

function ensureUpToDateVisits(
  existingVisits: VisitRecord[] = [],
): VisitRecord[] {
  const updatedVisits = [...existingVisits];
  const currentMonthLabel = getCurrentMonthLabel();

  const currentExists = updatedVisits.some(
    (v) => v.month.toLowerCase() === currentMonthLabel.toLowerCase(),
  );

  if (!currentExists) {
    updatedVisits.unshift({
      month: currentMonthLabel,
      completedDates: [],
    });
  }

  return updatedVisits;
}

function VisitsContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<Client | null>(null);

  useEffect(() => {
    const foundClient = MOCK_CLIENTS.find((c) => c.id === clientId);
    if (foundClient) {
      const autoUpdatedVisits = ensureUpToDateVisits(foundClient.visits || []);
      foundClient.visits = autoUpdatedVisits;
      setClient({ ...foundClient, visits: autoUpdatedVisits });
    }
  }, [clientId]);

  const handleAddVisit = (recordIdx: number) => {
    if (!client || !client.visits) return;

    const maxVisits = client.maxVisits || 4;
    const currentVisitsCount = client.visits[recordIdx].completedDates.length;

    if (currentVisitsCount >= maxVisits) {
      alert("Maximum visits reached for this month!");
      return;
    }

    const today = new Date();
    const formattedDate = `${String(today.getDate()).padStart(2, "0")}/${String(
      today.getMonth() + 1,
    ).padStart(2, "0")}/${String(today.getFullYear()).slice(-2)}`;

    const updatedVisits = [...client.visits];
    updatedVisits[recordIdx] = {
      ...updatedVisits[recordIdx],
      completedDates: [
        ...updatedVisits[recordIdx].completedDates,
        formattedDate,
      ],
    };

    setClient({ ...client, visits: updatedVisits });

    const targetIndex = MOCK_CLIENTS.findIndex((c) => c.id === client.id);
    if (targetIndex !== -1) {
      MOCK_CLIENTS[targetIndex].visits = updatedVisits;
    }
  };

  const currentMonthLabel = getCurrentMonthLabel();

  return (
    <div className="visits-container">
      <header className="visits-header">
        <button
          className="btn-back-minimal"
          onClick={() =>
            router.push(
              `/dashboard/clients/detail?name=${encodeURIComponent(
                client?.name || "",
              )}`,
            )
          }
        >
          ← Back
        </button>
        <div>
          <h1 className="visits-title">Monthly Visits Tracker</h1>
          <p className="visits-subtitle">
            {client?.name} {client?.surname} (Target: {client?.maxVisits || 4}{" "}
            visits/month)
          </p>
        </div>
      </header>

      <main className="visits-content-grid">
        <div className="visits-card-panel">
          <h2 className="panel-section-title">Visit Log</h2>

          {client?.visits && client.visits.length > 0 ? (
            <div className="visits-list">
              {client.visits.map((record, idx) => {
                const maxVisits = client.maxVisits || 4;
                const count = record.completedDates.length;
                const percentage = Math.min(
                  Math.round((count / maxVisits) * 100),
                  100,
                );
                const isCurrentMonth =
                  record.month.toLowerCase() ===
                  currentMonthLabel.toLowerCase();

                return (
                  <div key={idx} className="visit-row">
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
                          disabled={count >= maxVisits}
                          onClick={() => handleAddVisit(idx)}
                        >
                          {count >= maxVisits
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

                    {record.completedDates.length > 0 && (
                      <div className="dates-chips-list">
                        {record.completedDates.map((dateStr, dIdx) => (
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
