# Test Plan

Run the scripts in this order: `09_detection_rules_data.sql`, `10_fraud_detection_procedure.sql`, `11_reporting_views.sql`, and `12_test_scenarios.sql`.

## Functional tests

| Test | Setup and action | Expected result |
|---|---|---|
| High Amount | Insert a ₹60,000 successful transaction and analyse it. | High Amount contributes 30 points. |
| Night Transaction | Insert a 02:00 successful transaction and analyse it. | Night Transaction contributes 15 points. |
| New Device | Register a device one hour before payment; analyse payment. | New Device contributes 20 points. |
| New Beneficiary | Add a beneficiary one hour before a large payment; analyse it. | New Beneficiary contributes 25 points; the high-amount rule also matches. |
| Rapid Transactions | Insert five payments from one account in ten minutes; analyse the fifth. | Rapid Transactions contributes 25 points. |
| Unusual Amount | Insert an amount above five times the sender account average but below ₹50,000. | Unusual Amount contributes 20 points. |
| Location Change | Insert payment from a city other than the sender customer's home city. | Location Change contributes 15 points. |
| Account Drain | Insert a payment above 90% of the account balance. | Account Drain contributes 30 points; this sample also causes a high alert. |
| Repeated Failures | Insert three failed payments within one hour; analyse the third. | Repeated Failures contributes 20 points. |
| Normal transaction | Insert a small daytime payment from the home city and established device. | Score is 0 and no fraud alert is created. |
| Multi-rule transaction | Insert a high-value night payment using a new device in another city. | Multiple rules fire and a High alert is created. |

## Constraint tests

The three intentionally invalid `INSERT` statements at the end of `12_test_scenarios.sql` are commented out so the full script completes without errors. Run one at a time after removing its `--` prefix.

| Constraint | Expected MySQL result |
|---|---|
| Negative transaction amount | Rejected by `chk_transaction_amount`. |
| Duplicate customer email | Rejected by the unique email constraint. |
| Invalid account customer ID | Rejected by the accounts-to-customers foreign key. |

## Reporting checks

- `v_open_alerts` lists New and Under Review alerts.
- `v_high_risk_customers` ranks customers by open-alert score.
- `v_suspicious_transactions` shows the complete alert investigation detail.
- `v_account_transaction_ledger` shows debit and credit entries for each account.
- `EXPLAIN` output should show the sender, time, and risk-score indexes for the relevant queries.
