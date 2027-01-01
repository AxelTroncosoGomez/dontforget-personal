CREATE TABLE todos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  completed INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE bills (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE
);

CREATE TABLE bill_payments (
  bill_id INTEGER NOT NULL,
  month TEXT NOT NULL,
  paid INTEGER NOT NULL,
  amount INTEGER,
  paid_on TEXT,
  receipt_file TEXT,
  receipt_name TEXT,
  PRIMARY KEY (bill_id, month)
);

CREATE TABLE incomes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  amount INTEGER NOT NULL,
  date TEXT NOT NULL,
  receipt_file TEXT,
  receipt_name TEXT
);

CREATE TABLE expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category TEXT NOT NULL,
  place TEXT,
  date TEXT NOT NULL
);

CREATE TABLE expense_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  expense_id INTEGER NOT NULL,
  name TEXT NOT NULL,
  cost INTEGER NOT NULL
);

CREATE TABLE places (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category TEXT NOT NULL,
  name TEXT NOT NULL COLLATE NOCASE,
  UNIQUE (category, name)
);

CREATE INDEX expense_items_by_expense ON expense_items (expense_id);

INSERT INTO settings VALUES ('bills_tracked_since', '2026-12');

INSERT INTO bills (name) VALUES ('Arriendo'), ('Luz');

INSERT INTO bill_payments VALUES (1, '2026-12', 1, 450000, '2026-12-31', NULL, NULL);

INSERT INTO incomes VALUES (1, 1700689, '2026-12-30', 'a.pdf', 'sueldo.pdf');

INSERT INTO expenses VALUES (1, 'negocio', 'Don Luis', '2026-12-31');

INSERT INTO expense_items VALUES (1, 1, 'Pan', 5200);

INSERT INTO places (category, name) VALUES ('negocio', 'Don Luis');

INSERT INTO todos VALUES (1, 'Comprar pan', 0, 1, 1), (2, 'Pagar luz', 1, 2, 2);

PRAGMA user_version = 2;
