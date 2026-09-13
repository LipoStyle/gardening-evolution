"use client";

import { useState, useEffect } from "react";
import { useRouter } from "next/navigation";
import DashboardHeader from "../components/DashboardHeader/DashboardHeader";
import ClientCard from "./components/ClientCard/ClientCard";
import { supabase } from "@/lib/supabaseClient";
import { Client } from "@/data/clients";
import "./Clients.css";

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

export default function ClientsPage() {
  const router = useRouter();
  const [clients, setClients] = useState<Client[]>([]);
  const [loading, setLoading] = useState<boolean>(true);

  const currentMonthLabel = getCurrentMonthLabel();

  // Calculate total monthly income from all clients
  const totalMonthlyIncome = clients.reduce((acc, client) => {
    const value =
      typeof client.subscription === "number"
        ? client.subscription
        : parseFloat(client.subscription || "0");
    return acc + (isNaN(value) ? 0 : value);
  }, 0);

  // Fetch clients along with current month payment & visit data from Supabase
  useEffect(() => {
    async function fetchClients() {
      setLoading(true);

      // 1. Fetch all clients sorted by creation date
      const { data: clientsData, error: clientsError } = await supabase
        .from("clients")
        .select("*")
        .order("created_at", { ascending: false });

      if (clientsError) {
        console.error("Error fetching clients:", clientsError.message);
        setLoading(false);
        return;
      }

      if (!clientsData || clientsData.length === 0) {
        setClients([]);
        setLoading(false);
        return;
      }

      // 2. Fetch current month payment status for all clients
      const { data: paymentsData, error: paymentsError } = await supabase
        .from("client_payments")
        .select("client_id, paid")
        .ilike("month", currentMonthLabel);

      if (paymentsError) {
        console.error(
          "Error fetching payments summary:",
          paymentsError.message,
        );
      }

      // 3. Fetch current month visit logs for all clients
      const { data: visitsData, error: visitsError } = await supabase
        .from("client_visits")
        .select("client_id, completed_dates")
        .ilike("month", currentMonthLabel);

      if (visitsError) {
        console.error("Error fetching visits summary:", visitsError.message);
      }

      // Maps for quick lookup
      const paymentsMap = new Map<string, boolean>();
      if (paymentsData) {
        paymentsData.forEach((p) => {
          if (p.paid || !paymentsMap.has(p.client_id)) {
            paymentsMap.set(p.client_id, p.paid);
          }
        });
      }

      const visitsMap = new Map<string, number>();
      if (visitsData) {
        visitsData.forEach((v) => {
          const count = Array.isArray(v.completed_dates)
            ? v.completed_dates.length
            : 0;
          visitsMap.set(v.client_id, count);
        });
      }

      // Format clients with monthly payment and visit statistics
      const formattedClients: Client[] = clientsData.map((c) => ({
        id: c.id,
        name: c.name,
        surname: c.surname,
        gender: c.gender,
        mobile: c.mobile,
        city: c.city,
        subscription: c.subscription,
        maxVisits: c.max_visits,
        preferredDays: c.preferred_days,
        isPaidThisMonth: paymentsMap.get(c.id) ?? false,
        visitCount: visitsMap.get(c.id) ?? 0,
      }));

      setClients(formattedClients);
      setLoading(false);
    }

    fetchClients();
  }, [currentMonthLabel]);

  const handleBack = () => {
    router.push("/dashboard");
  };

  const handleCreateNew = () => {
    router.push("/dashboard/clients/create");
  };

  const handleDeleteClient = async (id: string) => {
    const { error } = await supabase.from("clients").delete().eq("id", id);

    if (error) {
      console.error("Error deleting client:", error.message);
      alert("Failed to delete client.");
      return;
    }

    setClients((prevClients) => prevClients.filter((c) => c.id !== id));
  };

  return (
    <div className="clients-container">
      <DashboardHeader />
      <main className="clients-main">
        {/* Header Section */}
        <div className="clients-header-section">
          <div className="clients-header-info">
            <h1 className="clients-title">Clients Directory</h1>
            <div
              className="clients-stats-group"
              style={{ display: "flex", gap: "1.5rem", alignItems: "center" }}
            >
              <p className="clients-subtitle">
                Total Clients: {clients.length}
              </p>
              <p className="clients-subtitle">
                Monthly Subscriptions:{" "}
                <strong>€{totalMonthlyIncome.toFixed(2)}</strong>
              </p>
            </div>
          </div>

          <div className="clients-header-actions">
            <button
              className="btn-clients-action btn-clients-back"
              onClick={handleBack}
            >
              ← Back
            </button>
            <button
              className="btn-clients-action btn-clients-create"
              onClick={handleCreateNew}
            >
              + Create New Client
            </button>
          </div>
        </div>

        {/* Loading State & Clients Grid */}
        {loading ? (
          <p className="jobs-empty-text">Loading clients...</p>
        ) : (
          <div className="clients-grid">
            {clients.map((client) => (
              <ClientCard
                key={client.id}
                client={client}
                onDelete={handleDeleteClient}
              />
            ))}
          </div>
        )}
      </main>
    </div>
  );
}
