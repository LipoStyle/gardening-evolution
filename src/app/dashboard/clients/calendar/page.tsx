"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { supabase } from "@/lib/supabaseClient";
import "../Clients.css";

interface DayVisitLog {
  id: string;
  client_id: string;
  visit_date: string;
  tasksDone: string[];
}

interface ClientSummary {
  id: string;
  name: string;
  surname: string;
}

function CalendarPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<ClientSummary | null>(null);
  const [logs, setLogs] = useState<DayVisitLog[]>([]);
  const [loading, setLoading] = useState<boolean>(true);

  // Form State
  const [visitDate, setVisitDate] = useState("");
  const [taskText, setTaskText] = useState("");
  const [currentTasks, setCurrentTasks] = useState<string[]>([]);
  const [saving, setSaving] = useState<boolean>(false);

  const fetchCalendarLogs = useCallback(async (cId: string) => {
    const { data, error } = await supabase
      .from("client_calendar_logs")
      .select("*")
      .eq("client_id", cId)
      .order("created_at", { ascending: false });

    if (error) {
      console.error("Error fetching visit calendar logs:", error.message);
      return [];
    }

    return (data || []).map((item) => ({
      id: item.id,
      client_id: item.client_id,
      visit_date: item.visit_date || "",
      tasksDone: Array.isArray(item.tasks_done) ? item.tasks_done : [],
    }));
  }, []);

  useEffect(() => {
    async function loadData() {
      if (!clientId) {
        setLoading(false);
        return;
      }

      setLoading(true);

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

      const calendarLogs = await fetchCalendarLogs(clientId);
      setLogs(calendarLogs);

      const today = new Date();
      const formattedToday = `${String(today.getDate()).padStart(2, "0")}/${String(
        today.getMonth() + 1,
      ).padStart(2, "0")}/${String(today.getFullYear()).slice(-2)}`;
      setVisitDate(formattedToday);

      setLoading(false);
    }

    loadData();
  }, [clientId, fetchCalendarLogs]);

  const handleAddTaskToLog = () => {
    if (!taskText.trim()) return;
    setCurrentTasks((prev) => [...prev, taskText.trim()]);
    setTaskText("");
  };

  const handleRemoveTaskFromDraft = (index: number) => {
    setCurrentTasks((prev) => prev.filter((_, i) => i !== index));
  };

  const handleSaveLog = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!clientId || !visitDate || currentTasks.length === 0) {
      alert("Please enter a valid date and at least one completed task.");
      return;
    }

    setSaving(true);

    const newRecord = {
      client_id: clientId,
      visit_date: visitDate.trim(),
      tasks_done: currentTasks,
    };

    const { data: inserted, error } = await supabase
      .from("client_calendar_logs")
      .insert([newRecord])
      .select();

    setSaving(false);

    if (error) {
      console.error("Error saving visit log:", error.message);
      alert(`Error saving log: ${error.message}`);
      return;
    }

    if (inserted && inserted.length > 0) {
      const addedLog: DayVisitLog = {
        id: inserted[0].id,
        client_id: inserted[0].client_id,
        visit_date: inserted[0].visit_date || visitDate,
        tasksDone: inserted[0].tasks_done || [],
      };

      setLogs((prev) => [addedLog, ...prev]);
      setCurrentTasks([]);
      setTaskText("");
    }
  };

  const handleDeleteLog = async (logId: string) => {
    const { error } = await supabase
      .from("client_calendar_logs")
      .delete()
      .eq("id", logId);

    if (error) {
      console.error("Error deleting visit log:", error.message);
      alert("Failed to delete log entry.");
      return;
    }

    setLogs((prev) => prev.filter((l) => l.id !== logId));
  };

  if (loading) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main
          className="clients-main"
          style={{ maxWidth: "800px", margin: "0 auto", padding: "2rem" }}
        >
          <p className="jobs-empty-text">Loading visit calendar...</p>
        </main>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main
          className="clients-main"
          style={{ maxWidth: "800px", margin: "0 auto", padding: "2rem" }}
        >
          <p>Client records not found.</p>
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
      <main
        className="clients-main"
        style={{ maxWidth: "800px", margin: "0 auto" }}
      >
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
            📅 Visit Calendar: {client.name} {client.surname}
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
            <div>
              <label
                style={{
                  display: "block",
                  color: "#a3b8aa",
                  fontSize: "0.85rem",
                  marginBottom: "0.3rem",
                }}
              >
                Visit Date
              </label>
              <input
                type="text"
                placeholder="Date (e.g. 13/09/26)"
                value={visitDate}
                onChange={(e) => setVisitDate(e.target.value)}
                style={{
                  width: "100%",
                  padding: "0.6rem",
                  borderRadius: "6px",
                  background: "rgba(255,255,255,0.05)",
                  border: "1px solid rgba(255,255,255,0.1)",
                  color: "#fff",
                }}
                required
              />
            </div>

            <div>
              <label
                style={{
                  display: "block",
                  color: "#a3b8aa",
                  fontSize: "0.85rem",
                  marginBottom: "0.3rem",
                }}
              >
                Add Tasks / Work Details
              </label>
              <div style={{ display: "flex", gap: "0.5rem" }}>
                <input
                  type="text"
                  placeholder="Add task completed..."
                  value={taskText}
                  onChange={(e) => setTaskText(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") {
                      e.preventDefault();
                      handleAddTaskToLog();
                    }
                  }}
                  style={{
                    flex: 1,
                    padding: "0.6rem",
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
                    padding: "0.6rem 1rem",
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
            </div>

            {currentTasks.length > 0 && (
              <ul
                style={{
                  color: "#e2e8f0",
                  fontSize: "0.9rem",
                  paddingLeft: "1.25rem",
                  display: "flex",
                  flexDirection: "column",
                  gap: "0.3rem",
                }}
              >
                {currentTasks.map((t, i) => (
                  <li key={i} style={{ position: "relative" }}>
                    <span>{t}</span>
                    <button
                      type="button"
                      onClick={() => handleRemoveTaskFromDraft(i)}
                      style={{
                        background: "none",
                        border: "none",
                        color: "#ef4444",
                        marginLeft: "0.5rem",
                        cursor: "pointer",
                        fontSize: "0.8rem",
                      }}
                    >
                      ✕ remove
                    </button>
                  </li>
                ))}
              </ul>
            )}

            <button
              type="submit"
              disabled={saving}
              style={{
                padding: "0.7rem",
                borderRadius: "6px",
                background: saving ? "rgba(34,197,94,0.5)" : "#22c55e",
                color: "#fff",
                fontWeight: "bold",
                border: "none",
                cursor: saving ? "not-allowed" : "pointer",
                marginTop: "0.5rem",
              }}
            >
              {saving ? "Saving Log..." : "Save Visit Log"}
            </button>
          </form>
        </div>

        {/* Saved Logs List */}
        <div style={{ display: "flex", flexDirection: "column", gap: "1rem" }}>
          <h2 style={{ fontSize: "1.2rem", color: "#fff" }}>
            Previous Visit Logs
          </h2>
          {logs.length > 0 ? (
            logs.map((log) => (
              <div
                key={log.id}
                style={{
                  background: "rgba(255,255,255,0.03)",
                  border: "1px solid rgba(255,255,255,0.08)",
                  padding: "1rem",
                  borderRadius: "10px",
                  display: "flex",
                  flexDirection: "column",
                  gap: "0.5rem",
                }}
              >
                <div
                  style={{
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                  }}
                >
                  <span
                    style={{
                      background: "rgba(34,197,94,0.2)",
                      color: "#4ade80",
                      padding: "0.2rem 0.6rem",
                      borderRadius: "4px",
                      fontWeight: "bold",
                      fontSize: "0.85rem",
                    }}
                  >
                    {log.visit_date}
                  </span>
                  <button
                    onClick={() => handleDeleteLog(log.id)}
                    style={{
                      background: "none",
                      border: "none",
                      color: "#ef4444",
                      fontSize: "0.8rem",
                      cursor: "pointer",
                    }}
                  >
                    Delete Entry
                  </button>
                </div>

                <ul
                  style={{
                    marginTop: "0.25rem",
                    color: "#e2e8f0",
                    fontSize: "0.9rem",
                    paddingLeft: "1.25rem",
                    display: "flex",
                    flexDirection: "column",
                    gap: "0.25rem",
                  }}
                >
                  {log.tasksDone.map((t, idx) => (
                    <li key={idx}>{t}</li>
                  ))}
                </ul>
              </div>
            ))
          ) : (
            <p style={{ color: "#a3b8aa", fontSize: "0.9rem" }}>
              No visit calendar logs recorded yet.
            </p>
          )}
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
