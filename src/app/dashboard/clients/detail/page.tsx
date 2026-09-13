"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useEffect, useState } from "react";
import { supabase } from "@/lib/supabaseClient";
import { Client } from "@/data/clients";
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
  const idParam = searchParams.get("id");

  const [client, setClient] = useState<Client | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [isPaidThisMonth, setIsPaidThisMonth] = useState<boolean>(false);
  const [visitCount, setVisitCount] = useState<number>(0);

  const currentMonthLabel = getCurrentMonthLabel();

  useEffect(() => {
    async function loadClientData() {
      setLoading(true);

      // 1. Fetch client info from Supabase by ID or Name
      let query = supabase.from("clients").select("*");
      if (idParam) {
        query = query.eq("id", idParam);
      } else if (nameParam) {
        query = query.ilike("name", nameParam);
      } else {
        setLoading(false);
        return;
      }

      const { data: clientData, error: clientError } = await query.single();

      if (clientError || !clientData) {
        console.error("Error fetching client details:", clientError?.message);
        setLoading(false);
        return;
      }

      const formattedClient: Client = {
        id: clientData.id,
        name: clientData.name,
        surname: clientData.surname,
        gender: clientData.gender,
        mobile: clientData.mobile,
        city: clientData.city,
        subscription: clientData.subscription,
        maxVisits: clientData.max_visits,
        preferredDays: clientData.preferred_days,
      };

      setClient(formattedClient);

      // 2. Fetch current month payment status
      const { data: paymentData } = await supabase
        .from("client_payments")
        .select("paid")
        .eq("client_id", clientData.id)
        .ilike("month", currentMonthLabel)
        .maybeSingle();

      if (paymentData) {
        setIsPaidThisMonth(paymentData.paid);
      }

      // 3. Fetch current month completed visits
      const { data: visitData } = await supabase
        .from("client_visits")
        .select("completed_dates")
        .eq("client_id", clientData.id)
        .ilike("month", currentMonthLabel)
        .maybeSingle();

      if (visitData && visitData.completed_dates) {
        setVisitCount(visitData.completed_dates.length);
      }

      setLoading(false);
    }

    loadClientData();
  }, [idParam, nameParam, currentMonthLabel]);

  const avatarSrc = client?.gender === "female" ? "/woman.webp" : "/man.webp";
  const maxVisits = client?.maxVisits || 4;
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

  const handleDelete = async () => {
    if (!client) return;
    if (
      window.confirm(
        `Are you sure you want to delete ${client.name} ${client.surname}?`,
      )
    ) {
      const { error } = await supabase
        .from("clients")
        .delete()
        .eq("id", client.id);

      if (error) {
        console.error("Error deleting client:", error.message);
        alert("Failed to delete client.");
        return;
      }

      router.push("/dashboard/clients");
    }
  };

  if (loading) {
    return (
      <div className="client-detail-wrapper" style={{ padding: "2rem" }}>
        <p>Loading client profile...</p>
      </div>
    );
  }

  if (!client) {
    return (
      <div className="client-detail-wrapper" style={{ padding: "2rem" }}>
        <p>Client not found.</p>
        <button
          className="btn-header btn-back"
          onClick={() => router.push("/dashboard/clients")}
          style={{ marginTop: "1rem" }}
        >
          ← Back to Clients
        </button>
      </div>
    );
  }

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
              alt={`${client.name} avatar`}
              className="avatar-img"
            />
          </div>

          <div className="client-info">
            <p>
              <strong>name:</strong> {client.name}
            </p>
            <p>
              <strong>surname:</strong> {client.surname}
            </p>
            <p>
              <strong>gender:</strong> {client.gender}
            </p>
            <p>
              <strong>mobile:</strong> {client.mobile || "N/A"}
            </p>
            <p>
              <strong>city:</strong> {client.city || "N/A"}
            </p>
            <p>
              <strong>Subscription:</strong>{" "}
              {client.subscription ? `${client.subscription}€` : "N/A"}
            </p>
            <p>
              <strong>Max Visits:</strong> {client.maxVisits || 4} / month
            </p>
            <p>
              <strong>Preferred Days:</strong>{" "}
              {client.preferredDays && client.preferredDays.length > 0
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
                className={`payment-status-badge ${
                  isPaidThisMonth ? "paid" : "unpaid"
                }`}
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
