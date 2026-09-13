import DashboardHeader from "./components/DashboardHeader/DashboardHeader";
import DashboardBody from "./components/DashboardBody/DashboardBody";

export default function DashboardPage() {
  return (
    <div
      style={{
        minHeight: "100vh",
        backgroundColor: "#06120b",
        color: "#f1f5f9",
      }}
    >
      <DashboardHeader />
      <main>
        <DashboardBody />
      </main>
    </div>
  );
}
