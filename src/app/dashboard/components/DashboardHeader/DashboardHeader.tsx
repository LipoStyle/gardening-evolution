"use client";

import { useRouter } from "next/navigation";
import "./DashboardHeader.css";

export default function DashboardHeader() {
  const router = useRouter();

  const handleLogout = () => {
    // Navigate back to the login page
    router.push("/");
  };

  return (
    <header className="dashboard-header">
      <div className="header-brand">Gardening Evolution</div>
      <button className="logout-btn" onClick={handleLogout}>
        Log Out
      </button>
    </header>
  );
}
