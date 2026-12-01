# Phase 9 – DB Bank Android UPI Application

## Purpose

`android_upi/` is a native Android application for demonstrating UPI payments alongside the DB Bank web portal. It is a second customer channel, not a separate banking database. Website and mobile payments use the same MySQL tables, stored procedure, triggers, fraud rules, account balances, beneficiaries, and transaction ledger.

## Architecture

```text
Android UPI app
    -> Flask mobile API (/api/mobile/*)
    -> MySQL transfer_money procedure
    -> transactions + triggers + analyze_transaction
    -> recipient account, fraud_alerts, statements and analyst dashboard
```

The phone uses a short-lived token stored in `mobile_sessions`; it does not contain the MySQL password. `sql/16_mobile_upi_support.sql` creates that table and refreshes the statement ledger view with reference numbers.

## Screens and features

- Customer ID and password sign-in using the same ten demo users as the web portal.
- Branded splash screen, fake six-digit login OTP, and fake six-digit UPI PIN.
- Account balances and account type display.
- Saved beneficiary picker containing the other nine demo customers.
- UPI payment form, QR scanner, and a direct UPI-ID payment path.
- Payment receipt with Android share/save flow and a local completion notification.
- Send-money, receive-money request, recent debit/credit transaction filters, profile, devices, and fraud-alert screens.
- Logout invalidates the mobile token.

UPI payments have a maximum amount of ₹1,00,000 because the procedure reads the `UPI` limit from `transfer_modes`. The app sends the payment to `/api/mobile/upi/pay`; Flask uses parameterized SQL to call `transfer_money`. The procedure starts a transaction, locks the sender account row, checks the balance/limit, inserts the transaction, invokes `analyze_transaction`, and commits or rolls back.

## Customer credentials

| ID | Password | Customer |
|---|---|---|
| CUST001 | Maze@001 | Rahul Sharma |
| CUST002 | Maze@002 | Priya Deshmukh |
| CUST003 | Maze@003 | Amit Patel |
| CUST004 | Maze@004 | Sneha Reddy |
| CUST005 | Maze@005 | Vikram Singh |
| CUST006 | Maze@006 | Ananya Iyer |
| CUST007 | Maze@007 | Rohan Kulkarni |
| CUST008 | Maze@008 | Kavya Nair |
| CUST009 | Maze@009 | Arjun Mehta |
| CUST010 | Maze@010 | Neha Verma |

## Running the app

1. Apply `sql/16_mobile_upi_support.sql` and `sql/17_mobile_upi_features.sql` after SQL files 01–15.
2. Start Flask from the project root with `python app.py`.
3. Open `android_upi` in Android Studio, wait for Gradle sync, then run an emulator.
4. Sign in as `CUST001` / `Maze@001`, choose one of the nine beneficiaries, enter an amount and any six-digit UPI PIN.
5. Sign into the recipient on the website or Android app to show the credit entry and updated balance.

For the Android Emulator, the configured address `http://10.0.2.2:5000` reaches Flask on the development computer. A physical Android phone needs the computer's LAN IP instead; this is local-demo clear-text traffic only and is not a production security configuration.
