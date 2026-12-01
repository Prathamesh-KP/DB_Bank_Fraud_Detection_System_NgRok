-- Select the FinWatch database before creating reporting views.
USE finwatch_db;

-- Create a view of alerts that still require bank-analyst attention.
CREATE OR REPLACE VIEW v_open_alerts AS
SELECT a.alert_id, a.transaction_id, c.customer_name, sender.account_number AS sender_account,
       t.amount, t.transaction_type, t.transaction_time, a.risk_score,
       a.severity, a.detection_reason, a.alert_status, a.created_at
FROM fraud_alerts AS a
INNER JOIN `transactions` AS t ON a.transaction_id = t.transaction_id
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id
INNER JOIN customers AS c ON sender.customer_id = c.customer_id
WHERE a.alert_status IN ('New', 'Under Review');

-- Create a view of customers ranked by their open-alert count and total fraud score.
CREATE OR REPLACE VIEW v_high_risk_customers AS
SELECT c.customer_id, c.customer_name, c.city,
       COUNT(a.alert_id) AS open_alert_count,
       COALESCE(SUM(a.risk_score), 0) AS total_fraud_score,
       CASE
           WHEN COALESCE(SUM(a.risk_score), 0) >= 60 THEN 'High'
           WHEN COALESCE(SUM(a.risk_score), 0) >= 30 THEN 'Medium'
           ELSE 'Low'
       END AS customer_risk_level
FROM customers AS c
LEFT JOIN accounts AS ac ON c.customer_id = ac.customer_id
LEFT JOIN `transactions` AS t ON ac.account_id = t.sender_account_id
LEFT JOIN fraud_alerts AS a ON t.transaction_id = a.transaction_id
    AND a.alert_status IN ('New', 'Under Review')
GROUP BY c.customer_id, c.customer_name, c.city;

-- Create a view summarizing alert volume and risk score by creation date.
CREATE OR REPLACE VIEW v_daily_alert_summary AS
SELECT DATE(created_at) AS alert_date,
       COUNT(*) AS total_alerts,
       SUM(CASE WHEN severity = 'High' THEN 1 ELSE 0 END) AS high_alerts,
       SUM(CASE WHEN severity = 'Medium' THEN 1 ELSE 0 END) AS medium_alerts,
       ROUND(AVG(risk_score), 2) AS average_risk_score
FROM fraud_alerts
GROUP BY DATE(created_at);

-- Create a view showing how often every detection rule has fired.
CREATE OR REPLACE VIEW v_rule_effectiveness AS
SELECT r.rule_id, r.rule_name, r.risk_points, r.threshold_value, r.status,
       COUNT(h.transaction_rule_hit_id) AS times_fired
FROM detection_rules AS r
LEFT JOIN transaction_rule_hits AS h ON r.rule_id = h.rule_id
GROUP BY r.rule_id, r.rule_name, r.risk_points, r.threshold_value, r.status;

-- Create a view joining suspicious transactions, alerts, and customer details.
CREATE OR REPLACE VIEW v_suspicious_transactions AS
SELECT a.alert_id, a.transaction_id, c.customer_id, c.customer_name, c.city AS home_city,
       sender.account_number AS sender_account, receiver.account_number AS receiver_account,
       t.amount, t.transaction_type, t.transaction_time, t.location,
       a.risk_score, a.severity, a.detection_reason, a.alert_status
FROM fraud_alerts AS a
INNER JOIN `transactions` AS t ON a.transaction_id = t.transaction_id
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id
INNER JOIN accounts AS receiver ON t.receiver_account_id = receiver.account_id
INNER JOIN customers AS c ON sender.customer_id = c.customer_id;

-- Create a view summarizing alert counts by the analyst review status.
CREATE OR REPLACE VIEW v_alert_review_status AS
SELECT alert_status, COUNT(*) AS alert_count,
       ROUND(AVG(risk_score), 2) AS average_risk_score
FROM fraud_alerts
GROUP BY alert_status;

-- Create a ledger view that presents every account movement as a debit or credit.
CREATE OR REPLACE VIEW v_account_transaction_ledger AS
SELECT t.transaction_id, sender.account_id, c.customer_id, c.customer_name,
       sender.account_number, t.transaction_time, t.transaction_type, t.location,
       t.amount AS debit_amount, 0.00 AS credit_amount, t.status
FROM `transactions` AS t
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id
INNER JOIN customers AS c ON sender.customer_id = c.customer_id
UNION ALL
SELECT t.transaction_id, receiver.account_id, c.customer_id, c.customer_name,
       receiver.account_number, t.transaction_time, t.transaction_type, t.location,
       0.00 AS debit_amount, t.amount AS credit_amount, t.status
FROM `transactions` AS t
INNER JOIN accounts AS receiver ON t.receiver_account_id = receiver.account_id
INNER JOIN customers AS c ON receiver.customer_id = c.customer_id;

-- Verify open alerts for the administrator dashboard.
SELECT * FROM v_open_alerts ORDER BY risk_score DESC;

-- Verify high-risk customer scores for the administrator dashboard.
SELECT * FROM v_high_risk_customers ORDER BY total_fraud_score DESC;

-- Verify debit and credit display for customer applications.
SELECT * FROM v_account_transaction_ledger
WHERE account_id = 1
ORDER BY transaction_time DESC;
