// src/data/admins.ts

export interface Admin {
  id: string;
  email: string;
  passwordHash: string; // Temporary plain text password for local testing
  name: string;
}

export const MOCK_ADMINS: Admin[] = [
  {
    id: "admin-1",
    email: "lipostylee@gmail.com",
    passwordHash: "1234",
    name: "Gardener Admin",
  },
  {
    id: "admin-2",
    email: "test@gardening.com",
    passwordHash: "123456",
    name: "Test User",
  },
];
