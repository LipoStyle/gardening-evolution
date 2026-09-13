"use client";

import { useRouter } from "next/navigation";
import { Client, MOCK_CLIENTS } from "@/data/clients";
import "./ClientCard.css";

interface ClientCardProps {
  client: Client;
  onDelete?: (id: string) => void;
}

export default function ClientCard({ client, onDelete }: ClientCardProps) {
  const router = useRouter();
  const avatarSrc = client.gender === "female" ? "/woman.webp" : "/man.webp";

  const handleView = () => {
    router.push(
      `/dashboard/clients/detail?name=${encodeURIComponent(client.name)}`,
    );
  };

  const handleUpdate = () => {
    router.push(`/dashboard/clients/edit?id=${client.id}`);
  };

  const handleDelete = () => {
    const confirmed = window.confirm(
      `Are you sure you want to delete ${client.name} ${client.surname}?`,
    );

    if (confirmed) {
      // Remove from array reference
      const index = MOCK_CLIENTS.findIndex((c) => c.id === client.id);
      if (index !== -1) {
        MOCK_CLIENTS.splice(index, 1);
      }

      // Trigger state update in parent page if provided
      if (onDelete) {
        onDelete(client.id);
      }
    }
  };

  return (
    <div className="client-card">
      <div className="client-header">
        <div className="client-avatar-wrapper">
          <img
            src={avatarSrc}
            alt={`${client.name} avatar`}
            className="client-avatar-img"
          />
        </div>
        <div>
          <div className="client-name">
            {client.name} {client.surname}
          </div>
          <div className="client-city-badge">{client.city}</div>
        </div>
      </div>

      <div className="client-details">
        <div className="client-detail-row">
          <span className="client-detail-label">Mobile</span>
          <span className="client-detail-value">{client.mobile}</span>
        </div>
        <div className="client-detail-row">
          <span className="client-detail-label">Subscription</span>
          <span className="subscription-tag">{client.subscription}€</span>
        </div>
      </div>

      <div className="client-card-actions">
        <button className="btn btn-view" onClick={handleView}>
          View
        </button>
        <button className="btn btn-update" onClick={handleUpdate}>
          Update
        </button>
        <button className="btn btn-delete" onClick={handleDelete}>
          Delete
        </button>
      </div>
    </div>
  );
}
