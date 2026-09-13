"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState } from "react";
import DashboardHeader from "@/app/dashboard/components/DashboardHeader/DashboardHeader";
import { MOCK_CLIENTS, PropertyTask } from "@/data/clients";
import "../Clients.css";
import "./Jobs.css";

function JobsPageContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const client = MOCK_CLIENTS.find((c) => c.id === clientId) || MOCK_CLIENTS[0];

  const [tasks, setTasks] = useState<PropertyTask[]>(
    client?.generalTasks || [],
  );
  const [taskText, setTaskText] = useState("");

  const handleAddTask = (e: React.FormEvent) => {
    e.preventDefault();
    if (!taskText.trim()) return;

    const newTask: PropertyTask = {
      id: `task-${Date.now()}`,
      text: taskText.trim(),
    };

    const updated = [...tasks, newTask];
    setTasks(updated);
    if (client) client.generalTasks = updated;
    setTaskText("");
  };

  const handleCompleteTask = (taskId: string) => {
    const updated = tasks.filter((t) => t.id !== taskId);
    setTasks(updated);
    if (client) client.generalTasks = updated;
  };

  return (
    <div className="clients-container">
      <DashboardHeader />
      <main className="clients-main jobs-page-wrapper">
        <div className="clients-header-section">
          <button
            className="btn-clients-action btn-clients-back"
            onClick={() => router.back()}
          >
            ← Back to Client
          </button>
          <h1 className="clients-title">
            📌 Pending Property Jobs: {client?.name} {client?.surname}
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
            <button type="submit" className="jobs-btn-submit">
              + Add Job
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
