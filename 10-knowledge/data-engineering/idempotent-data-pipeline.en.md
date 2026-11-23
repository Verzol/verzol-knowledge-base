---
title: "Idempotent data pipeline"
type: knowledge
domain: data-engineering
tags: [pipeline, idempotency, backfill, merge, example]
status: growing
confidence: high
lang: en
created: 2026-11-23
updated: 2026-11-23
sources:
  - "Maxime Beauchemin, Functional Data Engineering: a modern paradigm for batch data processing (2018)"
  - "PostgreSQL Documentation: MERGE"
related:
  - ../../60-glossary/etl-vs-elt.md
  - ../../60-glossary/scd.md
  - ../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md
translation: idempotent-data-pipeline.md
---

> Tiếng Việt: [idempotent-data-pipeline.md](idempotent-data-pipeline.md)

> Example note: a starter note that shows the structure of a knowledge note. Edit or delete it as you like.

## One-line summary

An idempotent pipeline leaves the target table in the same state no matter how many times it runs on the same input, which makes retries and backfills safe.

## Theory

Batch jobs always get re-run at some point: a task fails halfway, the scheduler retries it, or you backfill after fixing the logic. If the load step only appends rows with `INSERT`, every re-run adds another copy of the data.

Common techniques for idempotency:

- **Overwrite by partition**: each run deletes and rewrites the whole partition for the date being processed (delete-insert, or `INSERT OVERWRITE` on Hive/Spark).
- **MERGE / upsert by key**: match on the business key; update the row if it exists, insert it if it does not.
- **Parameterize by logical date**: use the run's date (for example `ds` in Airflow) instead of `now()`, so re-running an old date processes the same old data range.
- **Wrap it in a transaction**: delete and write in one transaction, so no reader ever sees a half-finished state.

## Examples

Delete-insert by date; running it any number of times gives the same result:

```sql
BEGIN;

DELETE FROM fact_transactions
WHERE txn_date = '2026-11-20';

INSERT INTO fact_transactions (txn_id, account_id, txn_date, amount)
SELECT txn_id, account_id, txn_date, amount
FROM staging_transactions
WHERE txn_date = '2026-11-20';

COMMIT;
```

Upserting a dimension with `MERGE` (PostgreSQL 15 and later):

```sql
MERGE INTO dim_customer AS t
USING staging_customer AS s
  ON t.customer_id = s.customer_id
WHEN MATCHED THEN
  UPDATE SET full_name = s.full_name, segment = s.segment
WHEN NOT MATCHED THEN
  INSERT (customer_id, full_name, segment)
  VALUES (s.customer_id, s.full_name, s.segment);
```

Trap: if the key contains `NULL`, the condition `ON t.key = s.key` is never true, so that row is inserted again on every run and the pipeline stops being idempotent. See the finding about NULL in UNIQUE constraints under Related.

## When to use, when not to

- Use it for: every batch job that can be retried or backfilled, especially daily fact tables and dimension tables.
- Use something else when: a pipeline step has side effects outside the warehouse (sending email, calling a payment API). A side effect cannot be "overwritten", so the receiving system needs an idempotency key instead.
- Append is acceptable when: the table is a raw append-only event log and downstream layers deduplicate by event id.

## Related

- [ETL vs ELT](../../60-glossary/etl-vs-elt.md)
- [SCD (Slowly Changing Dimension)](../../60-glossary/scd.md)
- [Finding: PostgreSQL allows multiple NULLs in a UNIQUE column](../../20-findings/2026-11-23-postgres-null-in-unique-constraint.md)
