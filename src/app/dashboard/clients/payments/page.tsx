"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect } from "react";
import { MOCK_CLIENTS, PaymentRecord, Client } from "@/data/clients";
import "./Payments.css";

function ensureUpToDatePayments(
  existingPayments: PaymentRecord[] = [],
): PaymentRecord[] {
  const updatedPayments = [...existingPayments];
  const today = new Date();
  const currentYear = today.getFullYear();
  const currentMonth = today.getMonth(); // 0 = Jan, 8 = Sep, 9 = Oct

  const monthNames = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
  ];

  const getMonthIndex = (year: number, monthIdx: number) =>
    year * 12 + monthIdx;
  const currentTotalMonths = getMonthIndex(currentYear, currentMonth);

  const recordedMonthIndices = new Set(
    updatedPayments.map((p) => {
      const parts = p.month.split(" ");
      const mIdx = monthNames.indexOf(parts[0]);
      const y = parseInt(parts[1], 10);
      return getMonthIndex(y, mIdx);
    }),
  );

  let latestRecorded = currentTotalMonths;
  if (recordedMonthIndices.size > 0) {
    latestRecorded = Math.max(...Array.from(recordedMonthIndices));
  }

  for (let m = latestRecorded; m <= currentTotalMonths; m++) {
    if (!recordedMonthIndices.has(m)) {
      const year = Math.floor(m / 12);
      const monthIdx = m % 12;
      const monthLabel = `${monthNames[monthIdx]} ${year}`;

      updatedPayments.unshift({
        month: monthLabel,
        paid: false,
      });
    }
  }

  return updatedPayments;
}

function PaymentsContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<Client | null>(null);

  useEffect(() => {
    const foundClient = MOCK_CLIENTS.find((c) => c.id === clientId);
    if (foundClient) {
      const autoUpdatedPayments = ensureUpToDatePayments(
        foundClient.payments || [],
      );
      foundClient.payments = autoUpdatedPayments;
      setClient({ ...foundClient, payments: autoUpdatedPayments });
    }
  }, [clientId]);

  const handleMarkAsPaid = (indexToUpdate: number) => {
    if (!client || !client.payments) return;

    const today = new Date();
    const formattedDate = `${String(today.getDate()).padStart(2, "0")}/${String(
      today.getMonth() + 1,
    ).padStart(2, "0")}/${String(today.getFullYear()).slice(-2)}`;

    const updatedPayments = [...client.payments];
    updatedPayments[indexToUpdate] = {
      ...updatedPayments[indexToUpdate],
      paid: true,
      paymentDate: formattedDate,
    };

    const updatedClient = { ...client, payments: updatedPayments };
    setClient(updatedClient);

    const targetIndex = MOCK_CLIENTS.findIndex((c) => c.id === client.id);
    if (targetIndex !== -1) {
      MOCK_CLIENTS[targetIndex].payments = updatedPayments;
    }
  };

  return (
    <div className="payments-container">
      <header className="payments-header">
        <button
          className="btn-back-minimal"
          onClick={() =>
            router.push(
              `/dashboard/clients/detail?name=${encodeURIComponent(
                client?.name || "",
              )}`,
            )
          }
        >
          ← Back
        </button>
        <div>
          <h1 className="payments-title">Payment History</h1>
          <p className="payments-subtitle">
            {client?.name} {client?.surname}
          </p>
        </div>
      </header>

      <main className="payments-content-grid">
        <div className="payments-card-panel">
          <h2 className="panel-section-title">Billing History</h2>

          {client?.payments && client.payments.length > 0 ? (
            <div className="payments-list">
              {client.payments.map((record, idx) => (
                <div
                  key={idx}
                  className={`payment-row ${record.paid ? "is-paid" : "is-pending"}`}
                >
                  <div className="payment-row-left">
                    <span className="payment-month-name">{record.month}</span>
                    <span className="payment-date-sub">
                      {record.paid
                        ? `Paid on ${record.paymentDate}`
                        : "Payment Pending / On Hold"}
                    </span>
                  </div>

                  <div className="payment-row-right">
                    {record.paid ? (
                      <span className="badge badge-paid">PAID</span>
                    ) : (
                      <button
                        className="btn-mark-paid"
                        onClick={() => handleMarkAsPaid(idx)}
                      >
                        Mark as Paid
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="no-payments-text">No payment records found.</p>
          )}
        </div>
      </main>
    </div>
  );
}

export default function PaymentsPage() {
  return (
    <Suspense
      fallback={<div className="payments-loading">Loading payments...</div>}
    >
      <PaymentsContent />
    </Suspense>
  );
}
