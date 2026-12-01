-- Select the FinWatch database before creating stored programs.
USE finwatch_db;

-- Remove the old function so this script can be run again safely.
DROP FUNCTION IF EXISTS get_avg_amount;

DELIMITER $$

-- Return the average value of successful transactions sent from one account.
CREATE FUNCTION get_avg_amount(p_account_id INT)
RETURNS DECIMAL(14,2)
READS SQL DATA
BEGIN
    DECLARE v_average_amount DECIMAL(14,2);
    SELECT COALESCE(AVG(amount), 0) INTO v_average_amount
    FROM `transactions`
    WHERE sender_account_id = p_account_id AND status = 'Success';
    RETURN v_average_amount;
END$$

-- Remove the old add_transaction procedure so this script can be run again safely.
DROP PROCEDURE IF EXISTS add_transaction$$

-- Add a successful transaction after checking the sender's account status and balance.
CREATE PROCEDURE add_transaction(
    IN p_sender_account_id INT, IN p_receiver_account_id INT,
    IN p_amount DECIMAL(14,2), IN p_transaction_type VARCHAR(20),
    IN p_transaction_time DATETIME, IN p_location VARCHAR(60), IN p_device_id INT
)
BEGIN
    DECLARE v_balance DECIMAL(14,2);
    DECLARE v_status VARCHAR(20);
    SELECT balance, status INTO v_balance, v_status
    FROM accounts WHERE account_id = p_sender_account_id;
    IF v_status <> 'Active' OR v_balance < p_amount THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Sender account is inactive or has insufficient balance';
    END IF;
    INSERT INTO `transactions` (sender_account_id, receiver_account_id, amount,
        transaction_type, transaction_time, location, device_id, status)
    VALUES (p_sender_account_id, p_receiver_account_id, p_amount,
        p_transaction_type, p_transaction_time, p_location, p_device_id, 'Success');
END$$

-- Remove the old mark_alert_reviewed procedure so this script can be run again safely.
DROP PROCEDURE IF EXISTS mark_alert_reviewed$$

-- Mark an alert as Reviewed after the bank analyst completes investigation.
CREATE PROCEDURE mark_alert_reviewed(IN p_alert_id INT)
BEGIN
    UPDATE fraud_alerts
    SET alert_status = 'Reviewed'
    WHERE alert_id = p_alert_id;
END$$

DELIMITER ;

-- Verify the average-amount function for Rahul Sharma's first account.
SELECT get_avg_amount(1) AS rahul_average_sent_amount;
