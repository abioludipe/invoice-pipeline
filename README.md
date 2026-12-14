# Invoice Processing Pipeline (n8n + OpenAI + Postgres)

Reads PDF invoices from Google Drive or Gmail, extracts the data with AI, checks the sums in code, and loads clean records into Postgres. Anything doubtful goes to a review queue with an email alert.

## The problem

Typing invoices in by hand is slow, and mistakes can go unnoticed. AI extraction alone isn't enough, because a model can misread a figure. Here, **AI reads the document and code decides whether to trust it.**

## How it works

```mermaid
flowchart LR
  D[Drive Trigger] --> DL[Download PDF] --> P[Prepare File]
  G[Gmail Trigger] --> P
  P --> AI[AI: extract] --> V[Validate] --> Q{Valid?}
  Q -- yes --> L[Load Invoice] --> I{Inserted?}
  Q -- no --> R[Queue for Review]
  I -- "no: duplicate" --> R
  R --> A[Alert: review]
```

| Workflow | Purpose |
| --- | --- |
| Invoice Pipeline | Intake, extraction, validation, load or review |
| Daily Digest | 08:00 email of loaded, review and error counts, plus open reviews |
| Errors | Email alert and run log entry when a live run fails |

## Reliability features

- **Validation:** required fields, real and non-future date, currency format, line quantity x price, subtotal, VAT and total (small rounding tolerance)
- **Duplicate protection:** unique supplier and invoice number
- **Single-statement writes:** invoice, lines and run log are saved together
- **Retries** on external calls (3 tries, 5 seconds apart)
- **Run log**, review queue and error workflow
- **Credentials** are stored in n8n, with none in the workflow files

## Setup

You need self-hosted n8n in Docker, an OpenAI API key, and a Google Cloud OAuth app with the Gmail and Drive APIs enabled.

1. Create the database (choose your own password; `n8n` is the n8n container name):

```bash
docker network create invoice-net
docker run -d --name invoices-db --network invoice-net -e POSTGRES_USER=invoice_app -e POSTGRES_PASSWORD=CHOOSE_ONE -e POSTGRES_DB=invoices -v invoices_pgdata:/var/lib/postgresql/data --restart unless-stopped postgres:17
docker network connect invoice-net n8n
docker cp schema.sql invoices-db:/tmp/schema.sql
docker exec invoices-db psql -U invoice_app -d invoices -f /tmp/schema.sql
```

2. In n8n, add credentials for Postgres (host `invoices-db`, port 5432, database `invoices`, SSL disabled), Google Drive, Gmail and OpenAI.
3. Import the three files in `workflows/`.
4. Replace the placeholders: select your credentials, your Drive folder and your alert email address (`demo@example.com`).
5. Set the error workflow in the settings of the pipeline and digest. Set the digest timezone.
6. Publish the workflows.

Model used: `gpt-6-luna`.

## Test results

All test documents are fictional.

| Test | Expected | Result |
| --- | --- | --- |
| `01-clean.pdf` | Loaded | Pass |
| `02-mixed-vat.pdf` | Loaded | Pass |
| `03-wrong-total.pdf` | Review: total mismatch | Pass |
| `04-wrong-line.pdf` | Review: line mismatch | Pass |
| `05-quote.pdf` | Review: not an invoice | Pass |
| `06-duplicate.pdf` | Review: duplicate | Pass |
| Email with two PDFs already loaded | Two duplicate reviews | Pass |
| Scanned copy of invoice 01 | Review: duplicate | Pass |
| Email with an image only | Ignored | Pass |
| Failed live run | Error alert | Pass |

## Known limits

- One invoice per PDF
- Credit notes go to review
- Discounts or delivery charges outside the line items go to review
- Non-PDF attachments are ignored without an alert
- Reviews are closed manually in the database
- The demo database user is a superuser; use a limited role in production
