# Analyst Dashboard Presentation Scenarios

Run `sql/20_analyst_demo_scenarios.sql` once in MySQL Workbench. The script creates the `load_analyst_demo_alerts()` procedure.

The Analyst Dashboard button **Load 9 suspicious demo transactions** runs this procedure. It creates internal payments between the ten demo customers and applies the existing `transfer_money` and `analyze_transaction` procedures.

The scenarios demonstrate High Amount, Night Transaction, New Device, New Beneficiary, Location Change and Rapid Transactions. High-risk payments are held as `Pending`, while medium-risk payments complete and remain open for review.

For a live SQL-only demo, run:

```sql
CALL load_analyst_demo_alerts();
SELECT * FROM v_open_alerts ORDER BY risk_score DESC, created_at DESC;
```

Each run adds nine new presentation transactions. Use the Analyst Dashboard to approve, reject, review, or mark the alerts as false positives.
