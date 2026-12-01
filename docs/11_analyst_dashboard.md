# Phase 10 - DB Bank Analyst Dashboard

## Purpose

The analyst dashboard is the bank-side application layer. It is separate from customer Net Banking and Android UPI screens. An analyst can monitor alerts produced by the SQL-only fraud engine and make a review decision.

## Access

Open /analyst/login. This is an academic demo login: any analyst ID and password create a short-lived analyst session. It is separate from the customer session and expires after ten minutes of inactivity.

## Dashboard functions

- Summary cards for alerts created today, open alerts, high-risk alerts, and held transactions.
- Open-alert queue with customer, account, reference number, time, amount, fraud score, severity, and readable detection reason.
- Approve and Reject controls for only Pending high-risk transfers.
- Reviewed and False Positive controls for completed transfers that need investigation.
- High-risk customer report, rule-effectiveness report, daily-alert report, and recent analyst decision log.

## Database implementation

- Fraud scoring still happens in analyze_transaction.
- approve_held_transaction and reject_held_transaction remain the procedures that move or reject held money.
- sql/18_analyst_dashboard_support.sql adds analyst_action_logs and v_recent_analyst_actions.
- Every Phase 10 decision is logged with the analyst ID, decision name, and time.

## Demo sequence

1. Log in at /analyst/login as fraud_analyst with any password.
2. Point out the four summary cards and the open-alert queue.
3. Choose a transaction marked Pending and click Approve or Reject.
4. Refresh the customer dashboard to show the new transaction state and balance.
5. Show the decision in Recent analyst decisions.
