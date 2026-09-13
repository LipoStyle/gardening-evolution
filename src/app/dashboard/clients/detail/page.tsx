"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense } from "react";
import { MOCK_CLIENTS } from "@/data/clients";
import "./ClientDetail.css";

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

function ClientDetailContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const nameParam = searchParams.get("name");

  const client = MOCK_CLIENTS.find(
    (c) => c.name.toLowerCase() === nameParam?.toLowerCase(),
  );

  const avatarSrc = client?.gender === "female" ? "/woman.webp" : "/man.webp";

  // Current Month Payment
  const currentMonthLabel = getCurrentMonthLabel();
  const currentMonthRecord = client?.payments?.find(
    (p) => p.month.toLowerCase() === currentMonthLabel.toLowerCase(),
  );
  const isPaidThisMonth = currentMonthRecord?.paid ?? false;

  // Current Month Visits
  const currentVisitsRecord = client?.visits?.find(
    (v) => v.month.toLowerCase() === currentMonthLabel.toLowerCase(),
  );
  const maxVisits = client?.maxVisits || 4;
  const visitCount = currentVisitsRecord?.completedDates?.length || 0;
  const visitPercentage = Math.min(
    Math.round((visitCount / maxVisits) * 100),
    100,
  );

  // Navigation handlers
  const navigateTo = (path: string) => {
    if (client) {
      router.push(`/dashboard/clients/${path}?id=${client.id}`);
    }
  };

  const handleEdit = () => {
    if (client) router.push(`/dashboard/clients/edit?id=${client.id}`);
  };

  const handleDelete = () => {
    if (!client) return;
    if (
      window.confirm(
        `Are you sure you want to delete ${client.name} ${client.surname}?`,
      )
    ) {
      const index = MOCK_CLIENTS.findIndex((c) => c.id === client.id);
      if (index !== -1) MOCK_CLIENTS.splice(index, 1);
      router.push("/dashboard/clients");
    }
  };

  return (
    <div className="client-detail-wrapper">
      <header className="detail-page-header">
        <button
          className="btn-header btn-back"
          onClick={() => router.push("/dashboard/clients")}
        >
          ← Back to Clients
        </button>

        <div className="header-actions">
          <button className="btn-header btn-edit" onClick={handleEdit}>
            Edit Client
          </button>
          <button className="btn-header btn-delete" onClick={handleDelete}>
            Delete Client
          </button>
        </div>
      </header>

      <div className="client-detail-layout">
        <aside className="client-sidebar">
          <div className="avatar-wrapper">
            <img
              src={avatarSrc}
              alt={`${client?.name || "Client"} avatar`}
              className="avatar-img"
            />
          </div>

          <div className="client-info">
            <p>
              <strong>name:</strong> {client?.name || "N/A"}
            </p>
            <p>
              <strong>surname:</strong> {client?.surname || "N/A"}
            </p>
            <p>
              <strong>gender:</strong> {client?.gender || "N/A"}
            </p>
            <p>
              <strong>mobile:</strong> {client?.mobile || "N/A"}
            </p>
            <p>
              <strong>city:</strong> {client?.city || "N/A"}
            </p>
            <p>
              <strong>Subscription:</strong>{" "}
              {client?.subscription ? `${client.subscription}€` : "N/A"}
            </p>
            <p>
              <strong>Max Visits:</strong> {client?.maxVisits || 4} / month
            </p>
            <p>
              <strong>Preferred Days:</strong>{" "}
              {client?.preferredDays && client.preferredDays.length > 0
                ? client.preferredDays.join(", ")
                : "Any"}
            </p>
          </div>
        </aside>

        <main className="client-dashboard-grid">
          {/* 1. Payment Card */}
          <div
            className="dashboard-card payment-card"
            onClick={() => navigateTo("payments")}
            style={{ cursor: "pointer" }}
          >
            <div className="payment-card-content">
              <span className="payment-title">Current Month Payment</span>
              <span
                className={`payment-status-badge ${isPaidThisMonth ? "paid" : "unpaid"}`}
              >
                {isPaidThisMonth ? "YES" : "NO"}
              </span>
            </div>
          </div>

          {/* 2. Visits Card */}
          <div
            className="dashboard-card visits-card"
            onClick={() => navigateTo("visits")}
            style={{ cursor: "pointer" }}
          >
            <div className="visits-card-content">
              <div className="visits-card-header">
                <span className="visits-title">Current Month Visits</span>
                <span className="visits-ratio">
                  {visitCount} / {maxVisits}
                </span>
              </div>
              <div className="visits-progress-track">
                <div
                  className="visits-progress-fill"
                  style={{ width: `${visitPercentage}%` }}
                ></div>
              </div>
            </div>
          </div>

          {/* 3. Pending Property Jobs Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("jobs")}
            style={{ cursor: "pointer" }}
          >
            <span>📌 pending jobs that need to be done in this property</span>
          </div>

          {/* 4. Remedies Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("remedies")}
            style={{ cursor: "pointer" }}
          >
            <span>🧪 all remedies that this property owns or need</span>
          </div>

          {/* 5. Tools Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("tools")}
            style={{ cursor: "pointer" }}
          >
            <span>🛠️ all tools that this property owns or need</span>
          </div>

          {/* 6. Plants Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("plants")}
            style={{ cursor: "pointer" }}
          >
            <span>🌱 all trees or plants that this property owns</span>
          </div>

          {/* 7. Calendar Log Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("calendar")}
            style={{ cursor: "pointer" }}
          >
            <span>📅 calendar log of work done on each visit</span>
          </div>

          {/* 8. Media Card */}
          <div
            className="dashboard-card"
            onClick={() => navigateTo("media")}
            style={{ cursor: "pointer" }}
          >
            <span>📷 content of pics or videos</span>
          </div>
        </main>
      </div>
    </div>
  );
}

export default function ClientDetailPage() {
  return (
    <Suspense fallback={<div>Loading client details...</div>}>
      <ClientDetailContent />
    </Suspense>
  );
}
