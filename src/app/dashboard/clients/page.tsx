"use client";

import { useState, useEffect } from "react";
import { useRouter } from "next/navigation";
import DashboardHeader from "../components/DashboardHeader/DashboardHeader";
import ClientCard from "./components/ClientCard/ClientCard";
import { MOCK_CLIENTS, Client } from "@/data/clients";
import "./Clients.css";

export default function ClientsPage() {
  const router = useRouter();
  const [clients, setClients] = useState<Client[]>([]);

  // Sync state with MOCK_CLIENTS on mount/navigation
  useEffect(() => {
    setClients([...MOCK_CLIENTS]);
  }, []);

  const handleBack = () => {
    router.push("/dashboard");
  };

  const handleCreateNew = () => {
    router.push("/dashboard/clients/create");
  };

  const handleDeleteClient = (id: string) => {
    // Remove from in-memory array
    const index = MOCK_CLIENTS.findIndex((c) => c.id === id);
    if (index !== -1) {
      MOCK_CLIENTS.splice(index, 1);
    }

    // Update active component state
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
            <p className="clients-subtitle">Total Clients: {clients.length}</p>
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

        {/* Clients Grid */}
        <div className="clients-grid">
          {clients.map((client) => (
            <ClientCard
              key={client.id}
              client={client}
              onDelete={handleDeleteClient}
            />
          ))}
        </div>
      </main>
    </div>
  );
}
