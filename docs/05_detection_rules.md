# Fraud Detection Rules

FinWatch uses only SQL rules. Each active rule contributes its configurable `risk_points` when it matches a transaction. The `analyze_transaction` procedure adds the points and classifies the result as Low, Medium, or High.

| Rule | Default condition | Points | Editable threshold |
|---|---|---:|---|
| High Amount | Successful amount is above ₹50,000 | 30 | Amount in INR |
| Night Transaction | Successful payment occurs from 00:00 to before 05:00 | 15 | Ending hour |
| New Device | Device was registered less than 24 hours earlier | 20 | Hours |
| New Beneficiary | Beneficiary is less than 24 hours old and payment is high-value | 25 | Beneficiary age in hours |
| Rapid Transactions | At least 5 successful payments occur within 10 minutes | 25 | Transaction count |
| Unusual Amount | Amount is over 5 times the sender account's average | 20 | Average multiplier |
| Location Change | Payment city differs from customer's home city | 15 | Not used; retained for a consistent rule table |
| Account Drain | Amount is above 90% of sender account balance | 30 | Percentage |
| Repeated Failures | At least 3 failed payments occur within one hour | 20 | Failed-payment count |

## Risk bands

| Score | Severity | Alert created? |
|---:|---|---|
| Below 30 | Low | No; the analysis is still saved in `transaction_analysis_logs`. |
| 30–59 | Medium | Yes. |
| 60 or more | High | Yes. |

## Editable settings

The administrator can change a rule without editing procedure code:

```sql
UPDATE detection_rules
SET risk_points = 35, threshold_value = 60000
WHERE rule_name = 'High Amount';
```

The administrator can temporarily disable a rule:

```sql
UPDATE detection_rules
SET status = 'Inactive'
WHERE rule_name = 'Night Transaction';
```

The next newly analysed transaction uses the changed setting. To reanalyse historical transactions after a rule change, clear the corresponding rows from `transaction_analysis_logs` and, if needed for a fresh alert demonstration, remove their related alert rows first.
