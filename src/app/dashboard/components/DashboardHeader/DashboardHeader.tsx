"use client";

import { useRouter } from "next/navigation";
import { supabase } from "@/lib/supabaseClient";
import "./DashboardHeader.css";

export default function DashboardHeader() {
  const router = useRouter();

  const handleLogout = async () => {
    // End the Supabase session, then go back to the login page.
    await supabase.auth.signOut();
    router.replace("/");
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
