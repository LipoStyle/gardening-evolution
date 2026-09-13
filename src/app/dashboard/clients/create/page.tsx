"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { supabase } from "@/lib/supabaseClient";
import "./CreateClient.css";

const DAYS_OF_WEEK = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

export default function CreateClientPage() {
  const router = useRouter();
  const [submitting, setSubmitting] = useState(false);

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

  const toggleDay = (day: string) => {
    setFormData((prev) => ({
      ...prev,
      preferredDays: prev.preferredDays.includes(day)
        ? prev.preferredDays.filter((d) => d !== day)
        : [...prev.preferredDays, day],
    }));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSubmitting(true);

    const newClientPayload = {
      name: formData.name,
      surname: formData.surname,
      gender: formData.gender,
      mobile: formData.mobile,
      city: formData.city,
      subscription: Number(formData.subscription) || 0,
      max_visits: Number(formData.maxVisits) || 4,
      preferred_days: formData.preferredDays,
    };

    const { error } = await supabase.from("clients").insert([newClientPayload]);

    setSubmitting(false);

    if (error) {
      console.error("Error creating client:", error.message);
      alert("Failed to create client. Please try again.");
      return;
    }

    router.push("/dashboard/clients");
  };

  return (
    <div className="create-client-container">
      <div className="top-header-row">
        <button
          type="button"
          className="btn-back-directory"
          onClick={() => router.push("/dashboard/clients")}
        >
          ← Back to Directory
        </button>
        <h1 className="form-title">Create New Client</h1>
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
              <label>Preferred Visit Days (Optional)</label>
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
              disabled={submitting}
              onClick={() => router.back()}
            >
              Cancel
            </button>
            <button type="submit" className="btn-primary" disabled={submitting}>
              {submitting ? "Saving..." : "Save Client"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
