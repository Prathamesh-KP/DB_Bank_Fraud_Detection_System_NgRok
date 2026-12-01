-- Select the FinWatch database before inserting detection rules.
USE finwatch_db;

-- Insert or update the nine editable, SQL-only fraud detection rules.
INSERT INTO detection_rules (rule_name, description, risk_points, threshold_value, status) VALUES
('High Amount', 'Transaction amount is greater than the configured INR amount.', 30, 50000.00, 'Active'),
('Night Transaction', 'Successful transaction occurs before the configured morning hour.', 15, 5.00, 'Active'),
('New Device', 'Successful transaction uses a device registered within the configured hours.', 20, 24.00, 'Active'),
('New Beneficiary', 'A large successful payment is made to a beneficiary added within the configured hours.', 25, 24.00, 'Active'),
('Rapid Transactions', 'Configured count of successful transactions occurs within ten minutes.', 25, 5.00, 'Active'),
('Unusual Amount', 'Transaction amount is greater than the configured multiple of the account average.', 20, 5.00, 'Active'),
('Location Change', 'Successful transaction city differs from the customer home city.', 15, 0.00, 'Active'),
('Account Drain', 'Successful transaction amount is greater than the configured percentage of account balance.', 30, 90.00, 'Active'),
('Repeated Failures', 'Configured count of failed transactions occurs within one hour.', 20, 3.00, 'Active')
ON DUPLICATE KEY UPDATE
    description = VALUES(description),
    risk_points = VALUES(risk_points),
    threshold_value = VALUES(threshold_value),
    status = VALUES(status);

-- Verify that all detection rules are available for analysis.
SELECT rule_id, rule_name, risk_points, threshold_value, status
FROM detection_rules
ORDER BY rule_id;
