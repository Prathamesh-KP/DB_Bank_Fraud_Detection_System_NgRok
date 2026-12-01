# Application Service API Design

The Flask API is a thin application layer for the Tkinter Net Banking application, the Android UPI application, and the administrator dashboard. It uses one shared `finwatch_db` database.

## Responsibilities

- Accept customer and administrator requests.
- Confirm that a customer owns the sender account and active device used for a payment.
- Call MySQL procedures for payment creation, fraud analysis, and alert review.
- Read MySQL views for ledgers, alerts, risk scores, and dashboard reports.
- Return JSON data to the user interfaces.

## SQL-only fraud boundary

The API does not contain fraud rules, risk-score formulas, or alert severity logic. A payment request follows this path:

```text
Application request
  -> Flask API
  -> add_transaction MySQL procedure
  -> transaction triggers update balances
  -> analyze_transaction MySQL procedure
  -> fraud_alerts and rule-hit tables
  -> JSON response to application
```

## Security note

This is a local academic prototype. The Android app communicates with the API and never stores the MySQL password. Production banking software would additionally require authentication, HTTPS, encryption, rate limiting, audit controls, and secure deployment.
