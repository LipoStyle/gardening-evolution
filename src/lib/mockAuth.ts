// src/lib/mockAuth.ts
import { MOCK_ADMINS, Admin } from "@/data/admins";

export function authenticateAdmin(
  email: string,
  password: string,
): Admin | null {
  const foundAdmin = MOCK_ADMINS.find(
    (admin) => admin.email === email && admin.passwordHash === password,
  );
  return foundAdmin || null;
}
