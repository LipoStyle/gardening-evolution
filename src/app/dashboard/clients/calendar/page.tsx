"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { MOCK_CLIENTS, DayVisitLog } from "@/data/clients";
import "../Clients.css";

function CalendarPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const client = MOCK_CLIENTS.find((c) => c.id === clientId) || MOCK_CLIENTS[0];

  const [logs, setLogs] = useState<DayVisitLog[]>(client?.calendarLogs || []);
  const [visitDate, setVisitDate] = useState("");
  const [taskText, setTaskText] = useState("");
  const [currentTasks, setCurrentTasks] = useState<string[]>([]);

  const handleAddTaskToLog = () => {
    if (!taskText.trim()) return;
    setCurrentTasks((prev) => [...prev, taskText.trim()]);
    setTaskText("");
  };

  const handleSaveLog = (e: React.FormEvent) => {
    e.preventDefault();
    if (!visitDate || currentTasks.length === 0) return;

    const newLog: DayVisitLog = {
      id: `log-${Date.now()}`,
      date: visitDate,
      tasksDone: currentTasks,
    };

    const updatedLogs = [newLog, ...logs];
    setLogs(updatedLogs);
    if (client) client.calendarLogs = updatedLogs;

    setVisitDate("");
    setCurrentTasks([]);
  };

  return (
    <div className="clients-container">
      <DashboardHeader />
      <main
        className="clients-main"
        style={{ maxWidth: "800px", margin: "0 auto" }}
      >
        <div className="clients-header-section">
          <button
            className="btn-clients-action btn-clients-back"
            onClick={() => router.back()}
          >
            ← Back to Client
          </button>
          <h1 className="clients-title">
            📅 Visit Calendar: {client?.name} {client?.surname}
          </h1>
        </div>

        {/* Add Visit Log Section */}
        <div
          style={{
            background: "rgba(12, 35, 20, 0.6)",
            padding: "1.25rem",
            borderRadius: "12px",
            marginBottom: "1.5rem",
            border: "1px solid rgba(255, 255, 255, 0.08)",
          }}
        >
          <h3 style={{ color: "#4ade80", marginBottom: "1rem" }}>
            Log Work Done On Visit
          </h3>
          <form
            onSubmit={handleSaveLog}
            style={{ display: "flex", flexDirection: "column", gap: "1rem" }}
          >
            <input
              type="text"
              placeholder="Date (e.g. 13/09/26)"
              value={visitDate}
              onChange={(e) => setVisitDate(e.target.value)}
              style={{
                padding: "0.5rem",
                borderRadius: "6px",
                background: "rgba(255,255,255,0.05)",
                border: "1px solid rgba(255,255,255,0.1)",
                color: "#fff",
              }}
              required
            />

            <div style={{ display: "flex", gap: "0.5rem" }}>
              <input
                type="text"
                placeholder="Add task completed..."
                value={taskText}
                onChange={(e) => setTaskText(e.target.value)}
                style={{
                  flex: 1,
                  padding: "0.5rem",
                  borderRadius: "6px",
                  background: "rgba(255,255,255,0.05)",
                  border: "1px solid rgba(255,255,255,0.1)",
                  color: "#fff",
                }}
              />
              <button
                type="button"
                onClick={handleAddTaskToLog}
                style={{
                  padding: "0.5rem 1rem",
                  borderRadius: "6px",
                  background: "rgba(34,197,94,0.2)",
                  color: "#4ade80",
                  border: "1px solid rgba(34,197,94,0.4)",
                  cursor: "pointer",
                }}
              >
                + Add Task
              </button>
            </div>

            {currentTasks.length > 0 && (
              <ul
                style={{
                  color: "#a3b8aa",
                  fontSize: "0.85rem",
                  paddingLeft: "1.25rem",
                }}
              >
                {currentTasks.map((t, i) => (
                  <li key={i}>{t}</li>
                ))}
              </ul>
            )}

            <button
              type="submit"
              style={{
                padding: "0.6rem",
                borderRadius: "6px",
                background: "#22c55e",
                color: "#fff",
                fontWeight: "bold",
                border: "none",
                cursor: "pointer",
              }}
            >
              Save Visit Log
            </button>
          </form>
        </div>

        {/* Saved Logs List */}
        <div style={{ display: "flex", flexDirection: "column", gap: "1rem" }}>
          {logs.map((log) => (
            <div
              key={log.id}
              style={{
                background: "rgba(255,255,255,0.03)",
                border: "1px solid rgba(255,255,255,0.08)",
                padding: "1rem",
                borderRadius: "10px",
              }}
            >
              <span
                style={{
                  background: "rgba(34,197,94,0.2)",
                  color: "#4ade80",
                  padding: "0.2rem 0.5rem",
                  borderRadius: "4px",
                  fontWeight: "bold",
                  fontSize: "0.8rem",
                }}
              >
                {log.date}
              </span>
              <ul
                style={{
                  marginTop: "0.5rem",
                  color: "#e2e8f0",
                  fontSize: "0.9rem",
                  paddingLeft: "1.25rem",
                }}
              >
                {log.tasksDone.map((t, idx) => (
                  <li key={idx}>{t}</li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      </main>
    </div>
  );
}

export default function CalendarPage() {
  return (
    <Suspense fallback={<div>Loading calendar...</div>}>
      <CalendarPageContent />
    </Suspense>
  );
}
