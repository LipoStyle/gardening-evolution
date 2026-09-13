"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect } from "react";
import { MOCK_CLIENTS } from "@/data/clients";
import "./EditClient.css";

const DAYS_OF_WEEK = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

function EditClientContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [formData, setFormData] = useState({
    name: "",
    surname: "",
    gender: "male",
    mobile: "",
    city: "",
    subscription: "",
    maxVisits: 4,
    preferredDays: [] as string[],
  });

  useEffect(() => {
    const foundClient = MOCK_CLIENTS.find((c) => c.id === clientId);
    if (foundClient) {
      setFormData({
        name: foundClient.name || "",
        surname: foundClient.surname || "",
        gender: foundClient.gender || "male",
        mobile: foundClient.mobile || "",
        city: foundClient.city || "",
        subscription: String(foundClient.subscription || ""),
        maxVisits: foundClient.maxVisits || 4,
        preferredDays: foundClient.preferredDays || [],
      });
    }
  }, [clientId]);

  const toggleDay = (day: string) => {
    setFormData((prev) => ({
      ...prev,
      preferredDays: prev.preferredDays.includes(day)
        ? prev.preferredDays.filter((d) => d !== day)
        : [...prev.preferredDays, day],
    }));
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();

    const targetIndex = MOCK_CLIENTS.findIndex((c) => c.id === clientId);
    if (targetIndex !== -1) {
      MOCK_CLIENTS[targetIndex] = {
        ...MOCK_CLIENTS[targetIndex],
        name: formData.name,
        surname: formData.surname,
        gender: formData.gender,
        mobile: formData.mobile,
        city: formData.city,
        subscription: Number(formData.subscription) || 0,
        maxVisits: Number(formData.maxVisits) || 4,
        preferredDays: formData.preferredDays,
      };
    }

    router.push(
      `/dashboard/clients/detail?name=${encodeURIComponent(formData.name)}`,
    );
  };

  return (
    <div className="edit-client-container">
      <div className="top-header-row">
        <button
          type="button"
          className="btn-back-directory"
          onClick={() => router.back()}
        >
          ← Back
        </button>
        <h1 className="form-title">Edit Client</h1>
      </div>

      <div className="form-wrapper-center">
        <form onSubmit={handleSubmit} className="form-card">
          <div className="form-grid">
            <div className="form-field">
              <label>First Name</label>
              <input
                required
                placeholder="e.g. Πέτρος"
                value={formData.name}
                onChange={(e) =>
                  setFormData({ ...formData, name: e.target.value })
                }
              />
            </div>

            <div className="form-field">
              <label>Last Name</label>
              <input
                required
                placeholder="e.g. Μπίτσος"
                value={formData.surname}
                onChange={(e) =>
                  setFormData({ ...formData, surname: e.target.value })
                }
              />
            </div>

            <div className="form-field">
              <label>Gender</label>
              <select
                value={formData.gender}
                onChange={(e) =>
                  setFormData({ ...formData, gender: e.target.value })
                }
              >
                <option value="male">Male</option>
                <option value="female">Female</option>
              </select>
            </div>

            <div className="form-field">
              <label>Mobile Phone</label>
              <input
                placeholder="e.g. +306912345678"
                value={formData.mobile}
                onChange={(e) =>
                  setFormData({ ...formData, mobile: e.target.value })
                }
              />
            </div>

            <div className="form-field">
              <label>City / Location</label>
              <input
                placeholder="e.g. Χρισσό"
                value={formData.city}
                onChange={(e) =>
                  setFormData({ ...formData, city: e.target.value })
                }
              />
            </div>

            <div className="form-field">
              <label>Subscription Rate (€)</label>
              <input
                type="number"
                placeholder="e.g. 325"
                value={formData.subscription}
                onChange={(e) =>
                  setFormData({ ...formData, subscription: e.target.value })
                }
              />
            </div>

            <div className="form-field">
              <label>Max Visits / Month</label>
              <input
                type="number"
                min="1"
                max="31"
                value={formData.maxVisits}
                onChange={(e) =>
                  setFormData({
                    ...formData,
                    maxVisits: Number(e.target.value),
                  })
                }
              />
            </div>

            <div className="form-field full-width">
              <label>Preferred Visit Days</label>
              <div className="days-selector">
                {DAYS_OF_WEEK.map((day) => (
                  <button
                    type="button"
                    key={day}
                    className={`day-chip ${
                      formData.preferredDays.includes(day) ? "selected" : ""
                    }`}
                    onClick={() => toggleDay(day)}
                  >
                    {day}
                  </button>
                ))}
              </div>
            </div>
          </div>

          <div className="form-divider" />

          <div className="form-actions">
            <button
              type="button"
              className="btn-cancel"
              onClick={() => router.back()}
            >
              Cancel
            </button>
            <button type="submit" className="btn-primary">
              Update Client
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

export default function EditClientPage() {
  return (
    <Suspense fallback={<div>Loading edit form...</div>}>
      <EditClientContent />
    </Suspense>
  );
}
