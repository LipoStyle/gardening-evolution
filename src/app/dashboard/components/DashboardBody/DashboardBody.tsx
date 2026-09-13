"use client";

import Link from "next/link";
import "./DashboardBody.css";

const categories = [
  { id: "1", name: "Products", href: "/dashboard/products" },
  { id: "2", name: "Services", href: "/dashboard/services" },
  { id: "3", name: "Clients", href: "/dashboard/clients" },
  { id: "4", name: "Reports", href: "/dashboard/reports" },
];

export default function DashboardBody() {
  return (
    <div className="dashboard-container">
      <div className="dashboard-grid">
        {categories.map((cat) => (
          <Link key={cat.id} href={cat.href} className="nav-card">
            <h3>{cat.name}</h3>
            <span className="card-link">Go to {cat.name} &rarr;</span>
          </Link>
        ))}
      </div>
    </div>
  );
}
