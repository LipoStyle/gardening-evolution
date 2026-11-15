import AuthGuard from "./components/AuthGuard/AuthGuard";

// Every page under /dashboard requires a signed-in user.
export default function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <AuthGuard>{children}</AuthGuard>;
}
