-- Select the FinWatch database before creating triggers.
USE finwatch_db;

-- Create a small log table to record changes to fraud-alert review status.
CREATE TABLE IF NOT EXISTS alert_review_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    alert_id INT NOT NULL,
    old_status VARCHAR(20) NOT NULL,
    new_status VARCHAR(20) NOT NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_review_logs_alert
        FOREIGN KEY (alert_id) REFERENCES fraud_alerts(alert_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Remove the old balance-check trigger so this script can be run again safely.
DROP TRIGGER IF EXISTS before_transaction_insert;

DELIMITER $$

-- Block successful transactions from frozen, closed, or insufficient-balance sender accounts.
CREATE TRIGGER before_transaction_insert
BEFORE INSERT ON `transactions`
FOR EACH ROW
BEGIN
    DECLARE v_balance DECIMAL(14,2);
    DECLARE v_status VARCHAR(20);
    IF NEW.sender_account_id = NEW.receiver_account_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction blocked: sender and receiver accounts must be different';
    END IF;
    IF NEW.status = 'Success' THEN
        SELECT balance, status INTO v_balance, v_status
        FROM accounts WHERE account_id = NEW.sender_account_id;
        IF v_status <> 'Active' OR v_balance < NEW.amount THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction blocked: sender account is inactive or balance is too low';
        END IF;
    END IF;
END$$

-- Remove the old balance-update trigger so this script can be run again safely.
DROP TRIGGER IF EXISTS after_transaction_insert$$

-- Update sender and receiver balances after a successful transaction is inserted.
CREATE TRIGGER after_transaction_insert
AFTER INSERT ON `transactions`
FOR EACH ROW
BEGIN
    IF NEW.status = 'Success' THEN
        UPDATE accounts SET balance = balance - NEW.amount
        WHERE account_id = NEW.sender_account_id;
        UPDATE accounts SET balance = balance + NEW.amount
        WHERE account_id = NEW.receiver_account_id;
    END IF;
END$$

-- Remove the old alert-review trigger so this script can be run again safely.
DROP TRIGGER IF EXISTS after_fraud_alert_update$$

-- Log an alert only when its review status is changed by an analyst.
CREATE TRIGGER after_fraud_alert_update
AFTER UPDATE ON fraud_alerts
FOR EACH ROW
BEGIN
    IF OLD.alert_status <> NEW.alert_status THEN
        INSERT INTO alert_review_logs (alert_id, old_status, new_status)
        VALUES (NEW.alert_id, OLD.alert_status, NEW.alert_status);
    END IF;
END$$

DELIMITER ;
