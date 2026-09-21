import DashboardHeader from "./components/DashboardHeader/DashboardHeader";
import DashboardBody from "./components/DashboardBody/DashboardBody";

export default function DashboardPage() {
  return (
    <div className="page-shell">
      <DashboardHeader />
      <main>
        <DashboardBody />
      </main>
    </div>
  );
}
