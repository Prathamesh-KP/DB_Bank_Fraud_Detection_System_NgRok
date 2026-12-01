-- Select the existing FinWatch database before applying the Net Banking migration.
USE finwatch_db;

-- Create a compatibility helper because older MySQL 8 releases lack ADD COLUMN IF NOT EXISTS.
DROP PROCEDURE IF EXISTS add_column_if_missing;
DELIMITER $$
CREATE PROCEDURE add_column_if_missing(IN p_table VARCHAR(64), IN p_column VARCHAR(64), IN p_definition TEXT)
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    SELECT COUNT(*) INTO v_exists FROM information_schema.columns
    WHERE table_schema = DATABASE() AND table_name = p_table AND column_name = p_column;
    IF v_exists = 0 THEN
        SET @migration_sql = CONCAT('ALTER TABLE `', p_table, '` ADD COLUMN `', p_column, '` ', p_definition);
        PREPARE migration_statement FROM @migration_sql;
        EXECUTE migration_statement;
        DEALLOCATE PREPARE migration_statement;
    END IF;
END$$
DELIMITER ;

-- Add presentation and banking details to saved beneficiaries.
CALL add_column_if_missing('beneficiaries', 'beneficiary_name', 'VARCHAR(100) NULL AFTER customer_id');
CALL add_column_if_missing('beneficiaries', 'nickname', 'VARCHAR(60) NULL AFTER beneficiary_name');
CALL add_column_if_missing('beneficiaries', 'ifsc', 'VARCHAR(11) NULL AFTER beneficiary_account');
CALL add_column_if_missing('beneficiaries', 'bank_name', 'VARCHAR(100) NULL AFTER ifsc');

-- Add Net Banking details to accounts without changing existing account data.
CALL add_column_if_missing('accounts', 'ifsc', "VARCHAR(11) NOT NULL DEFAULT 'FINW0000001' AFTER account_number");
CALL add_column_if_missing('accounts', 'branch_name', "VARCHAR(100) NOT NULL DEFAULT 'FinWatch Main Branch' AFTER ifsc");

-- Support internal and external payment details in the existing transactions table.
ALTER TABLE `transactions` MODIFY COLUMN receiver_account_id INT NULL;
CALL add_column_if_missing('transactions', 'receiver_account_number', 'VARCHAR(30) NULL AFTER receiver_account_id');
CALL add_column_if_missing('transactions', 'receiver_ifsc', 'VARCHAR(11) NULL AFTER receiver_account_number');
CALL add_column_if_missing('transactions', 'receiver_name', 'VARCHAR(100) NULL AFTER receiver_ifsc');
CALL add_column_if_missing('transactions', 'upi_id', 'VARCHAR(120) NULL AFTER receiver_name');
CALL add_column_if_missing('transactions', 'transfer_mode', "ENUM('IMPS','NEFT','RTGS','UPI','OWN') NULL AFTER transaction_type");
CALL add_column_if_missing('transactions', 'reference_no', 'VARCHAR(30) NULL AFTER transfer_mode');
CALL add_column_if_missing('transactions', 'charges', 'DECIMAL(12,2) NOT NULL DEFAULT 0.00 AFTER amount');
CALL add_column_if_missing('transactions', 'remarks', 'VARCHAR(200) NULL AFTER charges');
CALL add_column_if_missing('transactions', 'balance_after', 'DECIMAL(14,2) NULL AFTER remarks');

-- Add the unique reference used on receipts and statements only when it is missing.
DROP PROCEDURE IF EXISTS add_index_if_missing;
DELIMITER $$
CREATE PROCEDURE add_index_if_missing()
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    SELECT COUNT(*) INTO v_exists FROM information_schema.statistics
    WHERE table_schema = DATABASE() AND table_name = 'transactions' AND index_name = 'uq_transactions_reference_no';
    IF v_exists = 0 THEN
        CREATE UNIQUE INDEX uq_transactions_reference_no ON `transactions` (reference_no);
    END IF;
END$$
DELIMITER ;
CALL add_index_if_missing();
DROP PROCEDURE IF EXISTS add_index_if_missing;
DROP PROCEDURE IF EXISTS add_column_if_missing;

-- Create a login audit table for fake-login demonstrations.
CREATE TABLE IF NOT EXISTS login_history (
    login_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    login_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ip_address VARCHAR(45) NULL,
    device_id INT NULL,
    status ENUM('Success', 'Logout', 'Failed') NOT NULL DEFAULT 'Success',
    CONSTRAINT fk_login_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    CONSTRAINT fk_login_device FOREIGN KEY (device_id) REFERENCES devices(device_id)
) ENGINE=InnoDB;

-- Create transfer mode settings so limits and charges are data-driven.
CREATE TABLE IF NOT EXISTS transfer_modes (
    mode_code ENUM('IMPS', 'NEFT', 'RTGS', 'UPI', 'OWN') PRIMARY KEY,
    mode_name VARCHAR(50) NOT NULL,
    minimum_amount DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    maximum_amount DECIMAL(14,2) NULL,
    charge_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    charge_threshold DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    active TINYINT NOT NULL DEFAULT 1
) ENGINE=InnoDB;

-- Insert or update the five supported transfer modes.
INSERT INTO transfer_modes (mode_code, mode_name, minimum_amount, maximum_amount, charge_amount, charge_threshold) VALUES
('IMPS', 'IMPS - Instant Transfer', 1.00, 500000.00, 5.00, 1000.00),
('NEFT', 'NEFT - Bank Transfer', 1.00, 2500000.00, 2.50, 0.00),
('RTGS', 'RTGS - High Value Transfer', 200000.00, NULL, 25.00, 0.00),
('UPI', 'UPI Payment', 1.00, 100000.00, 0.00, 0.00),
('OWN', 'Own Account Transfer', 1.00, NULL, 0.00, 0.00)
ON DUPLICATE KEY UPDATE mode_name = VALUES(mode_name), minimum_amount = VALUES(minimum_amount),
    maximum_amount = VALUES(maximum_amount), charge_amount = VALUES(charge_amount),
    charge_threshold = VALUES(charge_threshold), active = 1;

-- Create a small bank lookup table for IFSC-prefix bank names.
CREATE TABLE IF NOT EXISTS banks (
    ifsc_prefix CHAR(4) PRIMARY KEY,
    bank_name VARCHAR(100) NOT NULL
) ENGINE=InnoDB;

-- Insert banks used by the local demo and common direct-transfer examples.
INSERT INTO banks (ifsc_prefix, bank_name) VALUES
('FINW', 'FinWatch Bank'), ('SBIN', 'State Bank of India'), ('HDFC', 'HDFC Bank'), ('ICIC', 'ICICI Bank')
ON DUPLICATE KEY UPDATE bank_name = VALUES(bank_name);

-- Create optional fake-OTP audit records for the web demonstration.
CREATE TABLE IF NOT EXISTS otp_log (
    otp_log_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    purpose VARCHAR(40) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    verified_at DATETIME NULL,
    status ENUM('Pending', 'Verified') NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_otp_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
) ENGINE=InnoDB;

-- Recreate the insert trigger so external transfers with a NULL receiver account are allowed.
DROP TRIGGER IF EXISTS before_transaction_insert;
DELIMITER $$
CREATE TRIGGER before_transaction_insert
BEFORE INSERT ON `transactions`
FOR EACH ROW
BEGIN
    DECLARE v_balance DECIMAL(14,2);
    DECLARE v_status VARCHAR(20);
    IF NEW.receiver_account_id IS NOT NULL AND NEW.sender_account_id = NEW.receiver_account_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction blocked: sender and receiver accounts must be different';
    END IF;
    IF NEW.status = 'Success' THEN
        SELECT balance, status INTO v_balance, v_status FROM accounts WHERE account_id = NEW.sender_account_id;
        IF v_status <> 'Active' OR v_balance < (NEW.amount + NEW.charges) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction blocked: sender account is inactive or balance is too low';
        END IF;
    END IF;
END$$

-- Recreate the balance trigger so it debits charges and supports external payments.
DROP TRIGGER IF EXISTS after_transaction_insert$$
CREATE TRIGGER after_transaction_insert
AFTER INSERT ON `transactions`
FOR EACH ROW
BEGIN
    IF NEW.status = 'Success' THEN
        UPDATE accounts SET balance = balance - NEW.amount - NEW.charges WHERE account_id = NEW.sender_account_id;
        IF NEW.receiver_account_id IS NOT NULL THEN
            UPDATE accounts SET balance = balance + NEW.amount WHERE account_id = NEW.receiver_account_id;
        END IF;
    END IF;
END$$

-- Add a beneficiary after simple duplicate and IFSC validation.
DROP PROCEDURE IF EXISTS add_beneficiary$$
CREATE PROCEDURE add_beneficiary(
    IN p_customer_id INT, IN p_name VARCHAR(100), IN p_nickname VARCHAR(60),
    IN p_account_number VARCHAR(30), IN p_ifsc VARCHAR(11), IN p_bank_name VARCHAR(100)
)
BEGIN
    IF p_ifsc NOT REGEXP '^[A-Z]{4}0[A-Z0-9]{6}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enter a valid IFSC such as FINW0000001';
    END IF;
    INSERT INTO beneficiaries (customer_id, beneficiary_name, nickname, beneficiary_account, ifsc, bank_name, added_date, status)
    VALUES (p_customer_id, p_name, p_nickname, p_account_number, p_ifsc, p_bank_name, NOW(), 'Active');
END$$

-- Transfer money atomically: lock sender, insert payment, analyse fraud, then commit or hold high risk.
DROP PROCEDURE IF EXISTS transfer_money$$
CREATE PROCEDURE transfer_money(
    IN p_sender_account_id INT, IN p_receiver_account_id INT, IN p_receiver_number VARCHAR(30),
    IN p_receiver_name VARCHAR(100), IN p_receiver_ifsc VARCHAR(11), IN p_upi_id VARCHAR(120),
    IN p_amount DECIMAL(14,2), IN p_mode VARCHAR(10), IN p_device_id INT,
    IN p_transaction_time DATETIME, IN p_location VARCHAR(60), IN p_remarks VARCHAR(200),
    OUT p_transaction_id INT, OUT p_reference_no VARCHAR(30), OUT p_message VARCHAR(200)
)
BEGIN
    DECLARE v_balance DECIMAL(14,2); DECLARE v_status VARCHAR(20); DECLARE v_min DECIMAL(14,2);
    DECLARE v_max DECIMAL(14,2); DECLARE v_charge DECIMAL(12,2); DECLARE v_charge_threshold DECIMAL(14,2);
    DECLARE v_total DECIMAL(14,2); DECLARE v_score INT DEFAULT 0; DECLARE v_type VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT balance, status INTO v_balance, v_status FROM accounts WHERE account_id = p_sender_account_id FOR UPDATE;
    SELECT minimum_amount, maximum_amount, charge_amount, charge_threshold INTO v_min, v_max, v_charge, v_charge_threshold
    FROM transfer_modes WHERE mode_code = p_mode AND active = 1;
    IF v_status <> 'Active' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This account is frozen or closed'; END IF;
    IF p_amount <= 0 OR p_amount < v_min OR (v_max IS NOT NULL AND p_amount > v_max) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Amount does not match the selected transfer mode limit';
    END IF;
    IF p_receiver_account_id IS NOT NULL AND p_receiver_account_id = p_sender_account_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Choose a different receiver account';
    END IF;
    IF p_mode <> 'UPI' AND p_receiver_ifsc NOT REGEXP '^[A-Z]{4}0[A-Z0-9]{6}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Enter a valid IFSC';
    END IF;
    IF p_amount <= v_charge_threshold THEN SET v_charge = 0.00; END IF;
    SET v_total = p_amount + v_charge;
    IF v_balance < v_total THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient balance including charges'; END IF;
    SET v_type = IF(p_mode = 'UPI', 'UPI', 'Transfer');
    INSERT INTO `transactions` (sender_account_id, receiver_account_id, receiver_account_number, receiver_ifsc,
        receiver_name, upi_id, amount, charges, transaction_type, transfer_mode, transaction_time, location,
        device_id, status, remarks)
    VALUES (p_sender_account_id, p_receiver_account_id, p_receiver_number, p_receiver_ifsc, p_receiver_name,
        p_upi_id, p_amount, v_charge, v_type, p_mode, p_transaction_time, p_location, p_device_id, 'Success', p_remarks);
    SET p_transaction_id = LAST_INSERT_ID();
    SET p_reference_no = CONCAT('FW', DATE_FORMAT(NOW(), '%Y%m%d'), LPAD(p_transaction_id, 8, '0'));
    SELECT balance INTO v_balance FROM accounts WHERE account_id = p_sender_account_id;
    UPDATE `transactions` SET reference_no = p_reference_no, balance_after = v_balance WHERE transaction_id = p_transaction_id;
    CALL analyze_transaction(p_transaction_id);
    SELECT risk_score INTO v_score FROM transaction_analysis_logs WHERE transaction_id = p_transaction_id;
    IF v_score >= 60 THEN
        UPDATE accounts SET balance = balance + v_total WHERE account_id = p_sender_account_id;
        IF p_receiver_account_id IS NOT NULL THEN UPDATE accounts SET balance = balance - p_amount WHERE account_id = p_receiver_account_id; END IF;
        UPDATE `transactions` SET status = 'Pending', balance_after = v_balance + v_total WHERE transaction_id = p_transaction_id;
        SET p_message = 'Transaction held for security verification';
    ELSE
        SET p_message = IF(v_score >= 30, 'Transaction completed and flagged for review', 'Transaction completed successfully');
    END IF;
    COMMIT;
END$$

-- Approve a held transaction after the analyst has reviewed the high-risk alert.
DROP PROCEDURE IF EXISTS approve_held_transaction$$
CREATE PROCEDURE approve_held_transaction(IN p_transaction_id INT)
BEGIN
    DECLARE v_sender INT; DECLARE v_receiver INT; DECLARE v_amount DECIMAL(14,2); DECLARE v_charges DECIMAL(12,2);
    DECLARE v_balance DECIMAL(14,2); DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT sender_account_id, receiver_account_id, amount, charges INTO v_sender, v_receiver, v_amount, v_charges
    FROM `transactions` WHERE transaction_id = p_transaction_id AND status = 'Pending' FOR UPDATE;
    SELECT balance INTO v_balance FROM accounts WHERE account_id = v_sender FOR UPDATE;
    IF v_balance < v_amount + v_charges THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Balance is no longer sufficient'; END IF;
    UPDATE accounts SET balance = balance - v_amount - v_charges WHERE account_id = v_sender;
    IF v_receiver IS NOT NULL THEN UPDATE accounts SET balance = balance + v_amount WHERE account_id = v_receiver; END IF;
    UPDATE `transactions` SET status = 'Success', balance_after = v_balance - v_amount - v_charges WHERE transaction_id = p_transaction_id;
    UPDATE fraud_alerts SET alert_status = 'Reviewed' WHERE transaction_id = p_transaction_id;
    COMMIT;
END$$

-- Reject a held transaction without moving money and mark its alert reviewed.
DROP PROCEDURE IF EXISTS reject_held_transaction$$
CREATE PROCEDURE reject_held_transaction(IN p_transaction_id INT)
BEGIN
    UPDATE `transactions` SET status = 'Failed' WHERE transaction_id = p_transaction_id AND status = 'Pending';
    UPDATE fraud_alerts SET alert_status = 'Reviewed' WHERE transaction_id = p_transaction_id;
END$$
DELIMITER ;

-- Create a reusable account-summary view for dashboard cards.
CREATE OR REPLACE VIEW v_account_summary AS
SELECT a.account_id, a.customer_id, a.account_number, a.account_type, a.balance, a.status,
       a.ifsc, a.branch_name, a.created_at, c.city
FROM accounts AS a INNER JOIN customers AS c ON a.customer_id = c.customer_id;

-- Create a reusable customer-alert view for customer security pages.
CREATE OR REPLACE VIEW v_customer_alerts AS
SELECT a.alert_id, t.sender_account_id, sender.customer_id, a.transaction_id, a.risk_score,
       a.severity, a.detection_reason, a.alert_status, a.created_at
FROM fraud_alerts AS a
INNER JOIN `transactions` AS t ON a.transaction_id = t.transaction_id
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id;
