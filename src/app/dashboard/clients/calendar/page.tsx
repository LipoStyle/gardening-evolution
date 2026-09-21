"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { supabase } from "@/lib/supabaseClient";
import "../Clients.css";
import "./Calendar.css";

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
        <main className="clients-main calendar-page-wrapper">
          <p className="jobs-empty-text">Loading visit calendar...</p>
        </main>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main calendar-page-wrapper">
          <p className="jobs-empty-text">Client records not found.</p>
          <button
            className="btn-clients-action btn-clients-back"
            onClick={() => router.push("/dashboard/clients")}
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
      <main className="clients-main calendar-page-wrapper">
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
            Visit Calendar: {client.name} {client.surname}
          </h1>
        </div>

        <div className="calendar-panel">
          <h3 className="calendar-panel-title">Log Work Done On Visit</h3>
          <form onSubmit={handleSaveLog} className="calendar-form">
            <div className="calendar-field">
              <label htmlFor="visit-date">Visit Date</label>
              <input
                id="visit-date"
                type="text"
                placeholder="Date (e.g. 13/09/26)"
                value={visitDate}
                onChange={(e) => setVisitDate(e.target.value)}
                className="calendar-input"
                required
              />
            </div>

            <div className="calendar-field">
              <label htmlFor="visit-task">Add Tasks / Work Details</label>
              <div className="calendar-task-row">
                <input
                  id="visit-task"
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
                  className="calendar-input"
                />
                <button
                  type="button"
                  onClick={handleAddTaskToLog}
                  className="calendar-btn-add"
                >
                  + Add Task
                </button>
              </div>
            </div>

            {currentTasks.length > 0 && (
              <ul className="calendar-draft-list">
                {currentTasks.map((t, i) => (
                  <li key={i}>
                    <span>{t}</span>
                    <button
                      type="button"
                      onClick={() => handleRemoveTaskFromDraft(i)}
                      className="calendar-draft-remove"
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
              className="calendar-btn-save"
            >
              {saving ? "Saving Log..." : "Save Visit Log"}
            </button>
          </form>
        </div>

        <div className="calendar-history">
          <h2 className="calendar-history-title">Previous Visit Logs</h2>
          {logs.length > 0 ? (
            logs.map((log) => (
              <div key={log.id} className="calendar-log-card">
                <div className="calendar-log-header">
                  <span className="calendar-date-badge">{log.visit_date}</span>
                  <button
                    onClick={() => handleDeleteLog(log.id)}
                    className="calendar-btn-delete"
                  >
                    Delete Entry
                  </button>
                </div>

                <ul className="calendar-log-tasks">
                  {log.tasksDone.map((t, idx) => (
                    <li key={idx}>{t}</li>
                  ))}
                </ul>
              </div>
            ))
          ) : (
            <p className="calendar-empty">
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
