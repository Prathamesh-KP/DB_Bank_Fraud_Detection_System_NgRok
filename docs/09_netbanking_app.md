# Net Banking Desktop Application

The FinWatch Framework Net Banking application is built with Python Tkinter. It is a customer-facing desktop interface and uses the Flask API rather than connecting directly to MySQL.

## Screens

| Screen | What it shows |
|---|---|
| Account Overview | Customer accounts, type, balance, and status. |
| Credit / Debit Ledger | Incoming payments as credits and outgoing payments as debits. |
| Transfer Money | Sender account, beneficiary, active device, amount, and transaction city. |
| Beneficiaries & Devices | Saved beneficiary accounts and registered customer devices. |

## Transfer flow

```text
Tkinter transfer form
  -> Flask /api/netbanking/transfers
  -> MySQL add_transaction procedure
  -> MySQL transaction triggers
  -> MySQL analyze_transaction procedure
  -> Risk score and severity shown in Tkinter
```

The desktop application does not calculate a fraud score. MySQL performs all balance checks and fraud analysis.
