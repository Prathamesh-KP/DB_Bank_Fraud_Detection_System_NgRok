-- Select the FinWatch database before running test scenarios.
USE finwatch_db;

-- Test 1: High Amount rule; expected result is High Amount in the analysis reason.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (5, 6, 60000.00, 'NetBanking', '2026-11-29 11:00:00', 'Hyderabad', 6, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity, a.detection_reason
FROM transaction_analysis_logs AS l
LEFT JOIN fraud_alerts AS a ON l.transaction_id = a.transaction_id
WHERE l.transaction_id = @test_transaction_id;

-- Test 2: Night Transaction rule; expected result is a Low score with no alert row.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (10, 11, 1000.00, 'UPI', '2026-11-29 02:00:00', 'Bengaluru', 9, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 3 setup: register a device one hour before the test transaction.
INSERT INTO devices (customer_id, device_name, device_type, registration_date, status)
VALUES (6, 'Ananya Test Mobile', 'Mobile', '2026-11-29 09:00:00', 'Active');
SET @test_device_id = LAST_INSERT_ID();

-- Test 3: New Device rule; expected result is a Low score with no alert row.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (8, 11, 1000.00, 'UPI', '2026-11-29 10:00:00', 'Chennai', @test_device_id, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 4 setup: add a beneficiary one hour before the test transaction.
INSERT INTO beneficiaries (customer_id, beneficiary_account, added_date, status)
VALUES (4, 'FW100011', '2026-11-29 10:00:00', 'Active');

-- Test 4: New Beneficiary rule; expected result includes High Amount and New Beneficiary.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (5, 11, 60000.00, 'NetBanking', '2026-11-29 11:00:00', 'Hyderabad', 6, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity, a.detection_reason
FROM transaction_analysis_logs AS l
LEFT JOIN fraud_alerts AS a ON l.transaction_id = a.transaction_id
WHERE l.transaction_id = @test_transaction_id;

-- Test 5 setup: insert five successful payments within ten minutes from account 14.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status) VALUES
(14, 15, 500.00, 'UPI', '2026-11-29 10:00:00', 'Lucknow', 12, 'Success'),
(14, 15, 500.00, 'UPI', '2026-11-29 10:02:00', 'Lucknow', 12, 'Success'),
(14, 15, 500.00, 'UPI', '2026-11-29 10:04:00', 'Lucknow', 12, 'Success'),
(14, 15, 500.00, 'UPI', '2026-11-29 10:06:00', 'Lucknow', 12, 'Success'),
(14, 15, 500.00, 'UPI', '2026-11-29 10:08:00', 'Lucknow', 12, 'Success');
SET @test_transaction_id = LAST_INSERT_ID() + 4;

-- Test 5: Rapid Transactions rule; expected result is a Low score of at least 25.
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 6: Unusual Amount rule; expected result is a Low score with Unusual Amount detected.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (2, 4, 40000.00, 'Transfer', '2026-11-29 12:00:00', 'Mumbai', 2, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 7: Location Change rule; expected result is a Low score with Location Change detected.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (10, 11, 1000.00, 'UPI', '2026-11-29 14:00:00', 'Delhi', 9, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 8: Account Drain rule; expected result includes Account Drain and a High alert.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (9, 11, 85000.00, 'Transfer', '2026-11-29 15:00:00', 'Bengaluru', 9, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity, a.detection_reason
FROM transaction_analysis_logs AS l
LEFT JOIN fraud_alerts AS a ON l.transaction_id = a.transaction_id
WHERE l.transaction_id = @test_transaction_id;

-- Test 9 setup: insert three failed payments within one hour from account 7.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status) VALUES
(7, 8, 500.00, 'UPI', '2026-11-29 16:00:00', 'Delhi', 7, 'Failed'),
(7, 8, 500.00, 'UPI', '2026-11-29 16:15:00', 'Delhi', 7, 'Failed'),
(7, 8, 500.00, 'UPI', '2026-11-29 16:30:00', 'Delhi', 7, 'Failed');
SET @test_transaction_id = LAST_INSERT_ID() + 2;

-- Test 9: Repeated Failures rule; expected result is a Low score of at least 20.
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 10: Normal transaction; expected result is a Low score of zero and no alert.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (15, 1, 1000.00, 'UPI', '2026-11-29 11:30:00', 'Lucknow', 12, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity
FROM transaction_analysis_logs AS l
WHERE l.transaction_id = @test_transaction_id;

-- Test 11 setup: register a new device for the multi-rule transaction.
INSERT INTO devices (customer_id, device_name, device_type, registration_date, status)
VALUES (1, 'Rahul Multi-rule Mobile', 'Mobile', '2026-11-29 00:30:00', 'Active');
SET @test_device_id = LAST_INSERT_ID();

-- Test 11: Multi-rule transaction; expected result includes High Amount, Night, New Device, Unusual Amount, and Location Change.
INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
VALUES (1, 3, 105000.00, 'UPI', '2026-11-29 02:00:00', 'Delhi', @test_device_id, 'Success');
SET @test_transaction_id = LAST_INSERT_ID();
CALL analyze_transaction(@test_transaction_id);
SELECT l.transaction_id, l.risk_score, l.severity, a.detection_reason
FROM transaction_analysis_logs AS l
LEFT JOIN fraud_alerts AS a ON l.transaction_id = a.transaction_id
WHERE l.transaction_id = @test_transaction_id;

-- Constraint test 1: run manually to confirm that a negative amount is rejected by the CHECK constraint.
-- INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount, transaction_type, transaction_time, location, device_id, status)
-- VALUES (1, 3, -100.00, 'UPI', '2026-11-29 18:00:00', 'Mumbai', 1, 'Success');

-- Constraint test 2: run manually to confirm that a duplicate email is rejected by the UNIQUE constraint.
-- INSERT INTO customers (customer_name, email, phone, city)
-- VALUES ('Duplicate Test', 'rahul.sharma@example.com', '9000000000', 'Mumbai');

-- Constraint test 3: run manually to confirm that an invalid customer foreign key is rejected.
-- INSERT INTO accounts (customer_id, account_number, account_type, balance, status)
-- VALUES (9999, 'FW999999', 'Savings', 1000.00, 'Active');

-- Use EXPLAIN to show the sender-account index used by a common transaction query.
EXPLAIN SELECT * FROM `transactions` WHERE sender_account_id = 1;

-- Use EXPLAIN to show the transaction-time index used by a date-range query.
EXPLAIN SELECT * FROM `transactions`
WHERE transaction_time BETWEEN '2026-11-28 00:00:00' AND '2026-11-29 23:59:59';

-- Use EXPLAIN to show the risk-score index used by a high-risk alert query.
EXPLAIN SELECT * FROM fraud_alerts WHERE risk_score >= 60;
