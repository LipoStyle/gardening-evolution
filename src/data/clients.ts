export interface RemedyItem {
  id: string;
  name: string;
  status: "owned" | "needed";
}
export interface PropertyTask {
  id: string;
  text: string; // e.g. "Fix drip line near olive tree"
}

export interface DayVisitLog {
  id: string;
  date: string; // e.g. "13/09/26"
  tasksDone: string[]; // e.g. ["Blew dirt off road", "Pruned roses"]
}

export interface PaymentRecord {
  month: string;
  paid: boolean;
  paymentDate?: string;
}

export interface VisitRecord {
  month: string;
  completedDates: string[];
}

export interface Client {
  id: string;
  name: string;
  surname: string;
  gender: string;
  mobile: string;
  city: string;
  subscription: number;
  maxVisits?: number;
  preferredDays?: string[];
  payments?: PaymentRecord[];
  visits?: VisitRecord[];

  // NEW PROPERTIES
  generalTasks?: PropertyTask[]; // Pending jobs for this property
  calendarLogs?: DayVisitLog[]; // History of what was done on each specific date
  remedies?: RemedyItem[];
}
export const MOCK_CLIENTS: Client[] = [
  {
    id: "client-1",
    name: "Πέτρος",
    surname: "Μπίτσος",
    gender: "male",
    mobile: "+306912345678",
    city: "Χρισσό",
    subscription: 325,
    maxVisits: 4,
    preferredDays: ["Mon", "Thu"],
    payments: [
      { month: "August 2026", paid: true, paymentDate: "12/08/26" },
      { month: "July 2026", paid: false },
    ],
    visits: [
      {
        month: "September 2026",
        completedDates: ["07/09/26", "13/09/26"],
      },
    ],
    // Pending general tasks for the property
    generalTasks: [
      { id: "t-1", text: "Fix leaky drip irrigation valve in back garden" },
      { id: "t-2", text: "Trim tall palm tree branches before winter" },
    ],
    // Dated logs of completed work
    calendarLogs: [
      {
        id: "c-1",
        date: "13/09/26",
        tasksDone: [
          "Blew dirt off main road",
          "Pruned rose bushes",
          "Applied remedies",
        ],
      },
      {
        id: "c-2",
        date: "07/09/26",
        tasksDone: [
          "Blew dirt off main road",
          "Pruned rose bushes",
          "Cleared backyard leaves",
        ],
      },
    ],
    remedies: [
      { id: "rem-1", name: "Copper Fungicide (Citrus)", status: "owned" },
      { id: "rem-2", name: "Potassium Soap (Aphids)", status: "needed" },
      { id: "rem-3", name: "Neem Oil (Scale Insects)", status: "owned" },
    ],
  },
];
