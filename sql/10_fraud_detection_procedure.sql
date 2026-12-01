-- Select the FinWatch database before creating fraud-analysis procedures.
USE finwatch_db;

-- Create an audit table so each transaction is analysed only once.
CREATE TABLE IF NOT EXISTS transaction_analysis_logs (
    analysis_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL UNIQUE,
    risk_score INT NOT NULL,
    severity ENUM('Low', 'Medium', 'High') NOT NULL,
    analysed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_analysis_score CHECK (risk_score >= 0),
    CONSTRAINT fk_analysis_transaction
        FOREIGN KEY (transaction_id) REFERENCES `transactions`(transaction_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create a table to record every rule hit, including hits that produce Low-risk results.
CREATE TABLE IF NOT EXISTS transaction_rule_hits (
    transaction_rule_hit_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL,
    rule_id INT NOT NULL,
    CONSTRAINT uq_transaction_rule UNIQUE (transaction_id, rule_id),
    CONSTRAINT fk_transaction_rule_transaction
        FOREIGN KEY (transaction_id) REFERENCES `transactions`(transaction_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_transaction_rule_rule
        FOREIGN KEY (rule_id) REFERENCES detection_rules(rule_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Remove the old single-transaction analysis procedure so this script can be run again safely.
DROP PROCEDURE IF EXISTS analyze_transaction;

DELIMITER $$

-- Analyse one transaction with every active rule and create an alert for Medium or High risk.
CREATE PROCEDURE analyze_transaction(IN p_transaction_id INT)
BEGIN
    DECLARE v_sender_account_id INT;
    DECLARE v_receiver_account_id INT;
    DECLARE v_customer_id INT;
    DECLARE v_device_id INT;
    DECLARE v_amount DECIMAL(14,2);
    DECLARE v_transaction_time DATETIME;
    DECLARE v_location VARCHAR(60);
    DECLARE v_transaction_status VARCHAR(20);
    DECLARE v_receiver_number VARCHAR(30);
    DECLARE v_customer_city VARCHAR(60);
    DECLARE v_device_registered_at DATETIME;
    DECLARE v_account_balance DECIMAL(14,2);
    DECLARE v_average_amount DECIMAL(14,2) DEFAULT 0;
    DECLARE v_transaction_count INT DEFAULT 0;
    DECLARE v_beneficiary_count INT DEFAULT 0;
    DECLARE v_risk_score INT DEFAULT 0;
    DECLARE v_severity VARCHAR(20);
    DECLARE v_reason TEXT DEFAULT '';
    DECLARE v_alert_id INT;
    DECLARE v_rule_id INT;
    DECLARE v_rule_points INT;
    DECLARE v_rule_threshold DECIMAL(14,2);
    DECLARE v_rule_status VARCHAR(20);
    DECLARE v_high_amount_threshold DECIMAL(14,2) DEFAULT 50000.00;
    DECLARE v_high_amount_hit TINYINT DEFAULT 0;
    DECLARE v_night_hit TINYINT DEFAULT 0;
    DECLARE v_new_device_hit TINYINT DEFAULT 0;
    DECLARE v_new_beneficiary_hit TINYINT DEFAULT 0;
    DECLARE v_rapid_hit TINYINT DEFAULT 0;
    DECLARE v_unusual_amount_hit TINYINT DEFAULT 0;
    DECLARE v_location_change_hit TINYINT DEFAULT 0;
    DECLARE v_account_drain_hit TINYINT DEFAULT 0;
    DECLARE v_repeated_failures_hit TINYINT DEFAULT 0;

    -- Stop duplicate analysis of the same transaction.
    IF EXISTS (SELECT 1 FROM transaction_analysis_logs WHERE transaction_id = p_transaction_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction has already been analysed';
    END IF;

    -- Read the transaction, account, customer, receiver, and device details needed by rules.
    SELECT t.sender_account_id, t.receiver_account_id, a.customer_id, t.device_id,
           t.amount, t.transaction_time, t.location, t.status, receiver.account_number,
           c.city, d.registration_date, a.balance
    INTO v_sender_account_id, v_receiver_account_id, v_customer_id, v_device_id,
         v_amount, v_transaction_time, v_location, v_transaction_status, v_receiver_number,
         v_customer_city, v_device_registered_at, v_account_balance
    FROM `transactions` AS t
    INNER JOIN accounts AS a ON t.sender_account_id = a.account_id
    INNER JOIN accounts AS receiver ON t.receiver_account_id = receiver.account_id
    INNER JOIN customers AS c ON a.customer_id = c.customer_id
    INNER JOIN devices AS d ON t.device_id = d.device_id
    WHERE t.transaction_id = p_transaction_id;

    -- Rule 1: add points when a successful transaction exceeds the High Amount threshold.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'High Amount';
    SET v_high_amount_threshold = v_rule_threshold;
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_amount > v_rule_threshold THEN
        SET v_high_amount_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'High Amount; ');
    END IF;

    -- Rule 2: add points when a successful transaction occurs during the configured night hours.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Night Transaction';
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND HOUR(v_transaction_time) < v_rule_threshold THEN
        SET v_night_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Night Transaction; ');
    END IF;

    -- Rule 3: add points when a successful transaction uses a recently registered device.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'New Device';
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND TIMESTAMPDIFF(HOUR, v_device_registered_at, v_transaction_time) >= 0
       AND TIMESTAMPDIFF(HOUR, v_device_registered_at, v_transaction_time) < v_rule_threshold THEN
        SET v_new_device_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'New Device; ');
    END IF;

    -- Rule 4: add points for a large successful payment to a recently added beneficiary.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'New Beneficiary';
    SELECT COUNT(*) INTO v_beneficiary_count
    FROM beneficiaries
    WHERE customer_id = v_customer_id
      AND beneficiary_account = v_receiver_number
      AND status = 'Active'
      AND added_date <= v_transaction_time
      AND TIMESTAMPDIFF(HOUR, added_date, v_transaction_time) < v_rule_threshold;
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_amount > v_high_amount_threshold AND v_beneficiary_count > 0 THEN
        SET v_new_beneficiary_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'New Beneficiary; ');
    END IF;

    -- Rule 5: add points when the sender reaches the configured count within ten minutes.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Rapid Transactions';
    SELECT COUNT(*) INTO v_transaction_count
    FROM `transactions`
    WHERE sender_account_id = v_sender_account_id
      AND status = 'Success'
      AND transaction_time BETWEEN DATE_SUB(v_transaction_time, INTERVAL 10 MINUTE)
          AND v_transaction_time;
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_transaction_count >= v_rule_threshold THEN
        SET v_rapid_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Rapid Transactions; ');
    END IF;

    -- Rule 6: add points when amount exceeds the configured multiple of normal account average.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Unusual Amount';
    SELECT COALESCE(AVG(amount), 0) INTO v_average_amount
    FROM `transactions`
    WHERE sender_account_id = v_sender_account_id
      AND status = 'Success'
      AND transaction_id <> p_transaction_id;
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_average_amount > 0 AND v_amount > (v_rule_threshold * v_average_amount) THEN
        SET v_unusual_amount_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Unusual Amount; ');
    END IF;

    -- Rule 7: add points when a successful transaction city differs from home city.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Location Change';
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_location <> v_customer_city THEN
        SET v_location_change_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Location Change; ');
    END IF;

    -- Rule 8: add points when a successful payment exceeds the configured balance percentage.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Account Drain';
    IF v_rule_status = 'Active' AND v_transaction_status = 'Success'
       AND v_amount > (v_account_balance * v_rule_threshold / 100) THEN
        SET v_account_drain_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Account Drain; ');
    END IF;

    -- Rule 9: add points when the sender reaches the configured failed count within one hour.
    SELECT rule_id, risk_points, threshold_value, status
    INTO v_rule_id, v_rule_points, v_rule_threshold, v_rule_status
    FROM detection_rules WHERE rule_name = 'Repeated Failures';
    SELECT COUNT(*) INTO v_transaction_count
    FROM `transactions`
    WHERE sender_account_id = v_sender_account_id
      AND status = 'Failed'
      AND transaction_time BETWEEN DATE_SUB(v_transaction_time, INTERVAL 1 HOUR)
          AND v_transaction_time;
    IF v_rule_status = 'Active' AND v_transaction_status = 'Failed'
       AND v_transaction_count >= v_rule_threshold THEN
        SET v_repeated_failures_hit = 1;
        SET v_risk_score = v_risk_score + v_rule_points;
        SET v_reason = CONCAT(v_reason, 'Repeated Failures; ');
    END IF;

    -- Convert the total risk score into a severity level.
    IF v_risk_score >= 60 THEN
        SET v_severity = 'High';
    ELSEIF v_risk_score >= 30 THEN
        SET v_severity = 'Medium';
    ELSE
        SET v_severity = 'Low';
    END IF;

    -- Save every matching rule so rule effectiveness includes Low-risk analysis too.
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'High Amount' AND v_high_amount_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Night Transaction' AND v_night_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'New Device' AND v_new_device_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'New Beneficiary' AND v_new_beneficiary_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Rapid Transactions' AND v_rapid_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Unusual Amount' AND v_unusual_amount_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Location Change' AND v_location_change_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Account Drain' AND v_account_drain_hit = 1;
    INSERT INTO transaction_rule_hits (transaction_id, rule_id)
    SELECT p_transaction_id, rule_id FROM detection_rules
    WHERE rule_name = 'Repeated Failures' AND v_repeated_failures_hit = 1;

    -- Create one fraud alert only for Medium or High severity.
    IF v_severity IN ('Medium', 'High') THEN
        INSERT INTO fraud_alerts (transaction_id, risk_score, detection_reason, severity)
        VALUES (p_transaction_id, v_risk_score, v_reason, v_severity);
        SET v_alert_id = LAST_INSERT_ID();

        -- Save every matching rule for the new alert.
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'High Amount' AND v_high_amount_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Night Transaction' AND v_night_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'New Device' AND v_new_device_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'New Beneficiary' AND v_new_beneficiary_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Rapid Transactions' AND v_rapid_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Unusual Amount' AND v_unusual_amount_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Location Change' AND v_location_change_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Account Drain' AND v_account_drain_hit = 1;
        INSERT INTO alert_rule_hits (alert_id, rule_id)
        SELECT v_alert_id, rule_id FROM detection_rules
        WHERE rule_name = 'Repeated Failures' AND v_repeated_failures_hit = 1;
    END IF;

    -- Record this analysis even when its score is Low and no alert is created.
    INSERT INTO transaction_analysis_logs (transaction_id, risk_score, severity)
    VALUES (p_transaction_id, v_risk_score, v_severity);
END$$

-- Remove the old all-transactions analysis procedure so this script can be run again safely.
DROP PROCEDURE IF EXISTS analyze_all_transactions$$

-- Analyse every transaction that has not yet been recorded in the analysis log.
CREATE PROCEDURE analyze_all_transactions()
BEGIN
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_transaction_id INT;
    DECLARE transaction_cursor CURSOR FOR
        SELECT t.transaction_id
        FROM `transactions` AS t
        LEFT JOIN transaction_analysis_logs AS l ON t.transaction_id = l.transaction_id
        WHERE l.transaction_id IS NULL
        ORDER BY t.transaction_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    OPEN transaction_cursor;
    read_loop: LOOP
        FETCH transaction_cursor INTO v_transaction_id;
        IF v_done THEN
            LEAVE read_loop;
        END IF;
        CALL analyze_transaction(v_transaction_id);
    END LOOP;
    CLOSE transaction_cursor;
END$$

DELIMITER ;

-- Analyse the sample transactions that have not yet been analysed.
CALL analyze_all_transactions();

-- Verify the created alerts and their scores after analysis.
SELECT alert_id, transaction_id, risk_score, severity, detection_reason, alert_status
FROM fraud_alerts
ORDER BY risk_score DESC, alert_id;
