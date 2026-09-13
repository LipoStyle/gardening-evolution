"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { supabase } from "@/lib/supabaseClient";
import "../Clients.css";
import "./Jobs.css";

interface JobTask {
  id: string;
  client_id: string;
  text: string;
  created_at?: string;
}

interface ClientSummary {
  id: string;
  name: string;
  surname: string;
}

function JobsPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<ClientSummary | null>(null);
  const [tasks, setTasks] = useState<JobTask[]>([]);
  const [taskText, setTaskText] = useState("");
  const [loading, setLoading] = useState<boolean>(true);
  const [adding, setAdding] = useState<boolean>(false);

  const fetchJobs = useCallback(async (cId: string) => {
    const { data, error } = await supabase
      .from("client_jobs")
      .select("*")
      .eq("client_id", cId)
      .order("created_at", { ascending: false });

    if (error) {
      console.error("Error fetching jobs:", error.message);
      return [];
    }

    return data || [];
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

      // 2. Fetch Pending Jobs
      const clientJobs = await fetchJobs(clientId);
      setTasks(clientJobs);

      setLoading(false);
    }

    loadData();
  }, [clientId, fetchJobs]);

  const handleAddTask = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!taskText.trim() || !clientId) return;

    setAdding(true);

    const { data: inserted, error } = await supabase
      .from("client_jobs")
      .insert([
        {
          client_id: clientId,
          text: taskText.trim(),
        },
      ])
      .select();

    setAdding(false);

    if (error) {
      console.error("Error adding job:", error.message);
      alert(`Failed to save job: ${error.message}`);
      return;
    }

    if (inserted && inserted.length > 0) {
      setTasks((prev) => [inserted[0], ...prev]);
      setTaskText("");
    }
  };

  const handleCompleteTask = async (taskId: string) => {
    const { error } = await supabase
      .from("client_jobs")
      .delete()
      .eq("id", taskId);

    if (error) {
      console.error("Error marking task complete:", error.message);
      alert("Failed to complete task.");
      return;
    }

    setTasks((prev) => prev.filter((t) => t.id !== taskId));
  };

  if (loading) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main jobs-page-wrapper">
          <p className="jobs-empty-text">Loading jobs...</p>
        </main>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="clients-container">
        <DashboardHeader />
        <main className="clients-main jobs-page-wrapper">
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
      <main className="clients-main jobs-page-wrapper">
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
            📌 Pending Property Jobs: {client.name} {client.surname}
          </h1>
        </div>

        <div className="jobs-card-panel">
          <h3 className="jobs-card-title">Add New Job Requirement</h3>
          <form onSubmit={handleAddTask} className="jobs-form">
            <input
              type="text"
              placeholder="e.g., Trim tall palm tree branches before winter..."
              value={taskText}
              onChange={(e) => setTaskText(e.target.value)}
              className="jobs-input"
              required
            />
            <button type="submit" disabled={adding} className="jobs-btn-submit">
              {adding ? "Adding..." : "+ Add Job"}
            </button>
          </form>
        </div>

        <div className="jobs-list">
          {tasks.length === 0 ? (
            <p className="jobs-empty-text">
              No pending jobs for this property.
            </p>
          ) : (
            tasks.map((task) => (
              <div key={task.id} className="jobs-item">
                <span>{task.text}</span>
                <button
                  onClick={() => handleCompleteTask(task.id)}
                  className="jobs-btn-done"
                >
                  ✓ Mark Done
                </button>
              </div>
            ))
          )}
        </div>
      </main>
    </div>
  );
}

export default function JobsPage() {
  return (
    <Suspense fallback={<div>Loading jobs...</div>}>
      <JobsPageContent />
    </Suspense>
  );
}
