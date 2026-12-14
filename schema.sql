CREATE TABLE IF NOT EXISTS invoices (
  id             integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  supplier_name  text NOT NULL,
  supplier_key   text GENERATED ALWAYS AS (lower(btrim(supplier_name))) STORED,
  invoice_number text NOT NULL,
  invoice_date   date NOT NULL,
  currency       char(3) NOT NULL,
  subtotal       numeric(12,2) NOT NULL,
  vat_total      numeric(12,2) NOT NULL,
  total          numeric(12,2) NOT NULL,
  source         text NOT NULL,
  file_name      text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  UNIQUE (supplier_key, invoice_number)
);

CREATE TABLE IF NOT EXISTS invoice_lines (
  id          integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  invoice_id  integer NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  description text,
  quantity    numeric(12,3),
  unit_price  numeric(12,4),
  net_amount  numeric(12,2),
  vat_rate    numeric(5,2)
);

CREATE TABLE IF NOT EXISTS review_queue (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  execution_id text,
  source       text,
  file_name    text,
  reasons      jsonb NOT NULL,
  extracted    jsonb,
  status       text NOT NULL DEFAULT 'open',
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS run_log (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  execution_id text,
  source       text,
  file_name    text,
  status       text NOT NULL CHECK (status IN ('loaded','review','error')),
  invoice_id   integer,
  detail       text,
  logged_at    timestamptz NOT NULL DEFAULT now()
);
