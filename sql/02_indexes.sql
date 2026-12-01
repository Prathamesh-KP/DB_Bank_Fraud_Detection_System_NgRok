-- Select the FinWatch database before creating indexes.
USE finwatch_db;

-- Speed up queries that find transactions sent from one account.
CREATE INDEX idx_transactions_sender_account
ON `transactions` (sender_account_id);

-- Speed up date and time filtering in transaction and fraud reports.
CREATE INDEX idx_transactions_time
ON `transactions` (transaction_time);

-- Speed up device-based transaction checks such as new-device analysis.
CREATE INDEX idx_transactions_device
ON `transactions` (device_id);

-- Speed up alert reports ordered or filtered by risk score.
CREATE INDEX idx_fraud_alerts_risk_score
ON fraud_alerts (risk_score);

-- Speed up searches for a customer's accounts and customer dashboard.
CREATE INDEX idx_accounts_customer
ON accounts (customer_id);

-- Speed up searches for new alerts on the administrator dashboard.
CREATE INDEX idx_fraud_alerts_status
ON fraud_alerts (alert_status, severity);
