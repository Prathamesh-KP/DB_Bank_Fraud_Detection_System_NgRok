# System Architecture

## Overview

FinWatch is a rule-based banking prototype with three application interfaces sharing one MySQL database: a Python Tkinter Net Banking desktop application, a native Android UPI application, and a Python Tkinter bank-administrator dashboard. A small API/service layer connects the apps safely to MySQL; it also keeps database credentials out of the mobile app. MySQL stores and validates all data, while SQL procedures apply configurable detection rules. Medium- and high-risk results become visible administrator alerts. Review outcomes can guide changes to rule points or thresholds.

```mermaid
flowchart LR
    A[Net Banking Desktop App<br/>Python Tkinter] --> D[Application Service / API]
    B[Android UPI App<br/>Kotlin / Android Studio] --> D
    C[Administrator Desktop Dashboard<br/>Python Tkinter] --> D
    D --> E[MySQL Database<br/>Tables, keys, constraints, indexes]
    E --> F[SQL Transaction Analysis Engine<br/>Rules, joins, aggregates,<br/>views, procedures, triggers]
    F --> G[Alerts and Reporting<br/>fraud_alerts and SQL views]
    G --> C
    C --> H[Feedback Loop<br/>Tune rule points and thresholds]
    H --> F
```

## Components

| Component | Responsibility |
|---|---|
| Net Banking desktop app | A Python Tkinter customer application for accounts, credit/debit history, beneficiaries, and Net Banking transfers. |
| Android UPI app | A Kotlin Android customer application for UPI payments and a personal UPI transaction history. |
| Application service/API | Receives application requests, calls safe MySQL procedures, and prevents direct database credentials from being placed in the Android app. |
| Administrator desktop dashboard | A Python Tkinter app showing customers, transactions, alerts, risk scores, rule effectiveness, and immediate in-app fraud notifications. |
| MySQL database | Stores normalized data and enforces relationships and data rules. |
| Transaction analysis engine | Uses SQL-only rules to compare amounts, time, device age, beneficiary age, location, balances, and failures. |
| Alerts and reporting | Saves notable results in `fraud_alerts` and exposes useful views. |
| Analyst/user | The analyst reads reports, investigates an alert, and changes its review status. Customers only see their own banking information. |
| Feedback loop | Adjusts active rules, risk points, or threshold values after analysts see false positives. |

## Processing flow

1. A customer creates a Net Banking transfer or UPI payment through the relevant application.
2. The application service/API calls a MySQL procedure, which inserts a transaction into `transactions`.
3. Transaction triggers protect account balances and update balances for successful transfers.
4. Call `analyze_transaction(transaction_id)`.
5. The procedure checks each active rule in `detection_rules` and totals its risk points.
6. If the score is Medium or High, insert one `fraud_alerts` row and one `alert_rule_hits` row for each fired rule.
7. The administrator dashboard queries `v_open_alerts` and displays a new-alert notification.
8. The analyst reads reporting views and marks the alert as reviewed or false positive.
9. The analyst can update a rule's `risk_points`, `threshold_value`, or `status` to tune future detections.

## Rule-based approach

No ML model is used. Each detection is explainable because its reason and the matching rule rows are saved. This makes the system easy to audit and explain during a DBMS viva.

## Application data flows

### Net Banking desktop application

1. The customer selects an account and views the account ledger view.
2. The application displays incoming transfers as credits and outgoing transfers as debits.
3. For a transfer, the application sends the account, beneficiary, amount, channel, device, and location to the service/API.
4. The service/API calls the MySQL `add_transaction` procedure.
5. MySQL validates the transfer, updates balances, runs fraud analysis, and returns the result.

### Android UPI application

1. The customer selects a linked account and enters the recipient UPI/account reference and amount.
2. The Android app sends the UPI payment request to the service/API using HTTPS in a real deployment.
3. The service/API calls the same MySQL transaction procedure with `transaction_type = 'UPI'`.
4. The application displays the returned transaction status and the customer can view their UPI transaction history.

### Administrator desktop dashboard

1. The dashboard refreshes `v_open_alerts` at an interval or after a new transaction is processed.
2. When a new Medium or High alert exists, it displays an in-app notification count and alert list.
3. The analyst opens the suspicious transaction, its customer, its risk score, and every matching rule.
4. The analyst marks the alert Reviewed or False Positive through the `mark_alert_reviewed` procedure.
