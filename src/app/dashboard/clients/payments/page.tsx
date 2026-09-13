"use client";

import { useSearchParams, useRouter } from "next/navigation";
import { Suspense, useState, useEffect, useCallback } from "react";
import { supabase } from "@/lib/supabaseClient";
import "./Payments.css";

interface PaymentRow {
  id?: string;
  client_id: string;
  month: string;
  paid: boolean;
  payment_date?: string | null;
}

interface ClientSummary {
  id: string;
  name: string;
  surname: string;
}

const MONTH_NAMES = [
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

export function PaymentsContent() {
  const searchParams = useSearchParams();
  const router = useRouter();
  const clientId = searchParams.get("id");

  const [client, setClient] = useState<ClientSummary | null>(null);
  const [payments, setPayments] = useState<PaymentRow[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [updatingId, setUpdatingId] = useState<string | null>(null);

  const syncAndFetchPayments = useCallback(async (cId: string) => {
    // 1. Fetch existing payments from Supabase
    const { data: existingRecords, error } = await supabase
      .from("client_payments")
      .select("*")
      .eq("client_id", cId);

    if (error) {
      console.error("Error fetching client payments:", error.message);
      return [];
    }

    let currentPayments: PaymentRow[] = existingRecords || [];

    // Filter out potential duplicates already stored in DB by month name
    const uniqueMap = new Map<string, PaymentRow>();
    currentPayments.forEach((p) => {
      const key = p.month.toLowerCase().trim();
      // Keep paid record if duplicate exists
      if (!uniqueMap.has(key) || p.paid) {
        uniqueMap.set(key, p);
      }
    });
    currentPayments = Array.from(uniqueMap.values());

    // 2. Ensure current month record exists
    const today = new Date();
    const currentYear = today.getFullYear();
    const currentMonthIdx = today.getMonth();
    const currentMonthLabel = `${MONTH_NAMES[currentMonthIdx]} ${currentYear}`;

    const existsCurrentMonth = currentPayments.some(
      (p) =>
        p.month.toLowerCase().trim() === currentMonthLabel.toLowerCase().trim(),
    );

    if (!existsCurrentMonth) {
      const newPayment = {
        client_id: cId,
        month: currentMonthLabel,
        paid: false,
      };

      const { data: inserted, error: insertError } = await supabase
        .from("client_payments")
        .upsert(newPayment, { onConflict: "client_id,month" })
        .select();

      if (!insertError && inserted && inserted.length > 0) {
        currentPayments.push(inserted[0]);
      }
    }

    // Sort descending by month/year
    currentPayments.sort((a, b) => {
      const parseDate = (mStr: string) => {
        const [m, y] = mStr.split(" ");
        return new Date(parseInt(y, 10), MONTH_NAMES.indexOf(m)).getTime();
      };
      return parseDate(b.month) - parseDate(a.month);
    });

    return currentPayments;
  }, []);

  useEffect(() => {
    async function loadData() {
      if (!clientId) {
        setLoading(false);
        return;
      }

      setLoading(true);

      const { data: clientData, error: clientErr } = await supabase
        .from("clients")
        .select("id, name, surname")
        .eq("id", clientId)
        .single();

      if (clientErr || !clientData) {
        console.error("Error loading client info:", clientErr?.message);
        setLoading(false);
        return;
      }

      setClient(clientData);

      const paymentList = await syncAndFetchPayments(clientId);
      setPayments(paymentList);
      setLoading(false);
    }

    loadData();
  }, [clientId, syncAndFetchPayments]);

  const handleMarkAsPaid = async (paymentRecord: PaymentRow) => {
    if (!paymentRecord.id) return;

    setUpdatingId(paymentRecord.id);

    const today = new Date();
    const formattedDate = `${String(today.getDate()).padStart(2, "0")}/${String(
      today.getMonth() + 1,
    ).padStart(2, "0")}/${String(today.getFullYear()).slice(-2)}`;

    const { error } = await supabase
      .from("client_payments")
      .update({
        paid: true,
        payment_date: formattedDate,
      })
      .eq("id", paymentRecord.id);

    setUpdatingId(null);

    if (error) {
      console.error("Error updating payment status:", error.message);
      alert("Failed to update payment status.");
      return;
    }

    setPayments((prev) =>
      prev.map((p) =>
        p.id === paymentRecord.id
          ? { ...p, paid: true, payment_date: formattedDate }
          : p,
      ),
    );
  };

  if (loading) {
    return (
      <div className="payments-container" style={{ padding: "2rem" }}>
        <p className="payments-loading">Loading payment history...</p>
      </div>
    );
  }

  if (!clientId || !client) {
    return (
      <div className="payments-container" style={{ padding: "2rem" }}>
        <p>Client payment records not found.</p>
        <button
          className="btn-back-minimal"
          onClick={() => router.push("/dashboard/clients")}
          style={{ marginTop: "1rem" }}
        >
          ← Back to Clients
        </button>
      </div>
    );
  }

  return (
    <div className="payments-container">
      <header className="payments-header">
        <button
          className="btn-back-minimal"
          onClick={() =>
            router.push(`/dashboard/clients/detail?id=${client.id}`)
          }
        >
          ← Back
        </button>
        <div>
          <h1 className="payments-title">Payment History</h1>
          <p className="payments-subtitle">
            {client.name} {client.surname}
          </p>
        </div>
      </header>

      <main className="payments-content-grid">
        <div className="payments-card-panel">
          <h2 className="panel-section-title">Billing History</h2>

          {payments.length > 0 ? (
            <div className="payments-list">
              {payments.map((record) => (
                <div
                  key={record.id || record.month}
                  className={`payment-row ${
                    record.paid ? "is-paid" : "is-pending"
                  }`}
                >
                  <div className="payment-row-left">
                    <span className="payment-month-name">{record.month}</span>
                    <span className="payment-date-sub">
                      {record.paid
                        ? `Paid on ${record.payment_date || "N/A"}`
                        : "Payment Pending / On Hold"}
                    </span>
                  </div>

                  <div className="payment-row-right">
                    {record.paid ? (
                      <span className="badge badge-paid">PAID</span>
                    ) : (
                      <button
                        className="btn-mark-paid"
                        disabled={updatingId === record.id}
                        onClick={() => handleMarkAsPaid(record)}
                      >
                        {updatingId === record.id
                          ? "Saving..."
                          : "Mark as Paid"}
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
