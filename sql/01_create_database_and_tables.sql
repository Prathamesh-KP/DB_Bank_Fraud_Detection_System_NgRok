-- Create the FinWatch database if it does not already exist.
CREATE DATABASE IF NOT EXISTS finwatch_db;

-- Select the FinWatch database for all following commands.
USE finwatch_db;

-- Create the customers table to store bank customer details.
CREATE TABLE IF NOT EXISTS customers (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    email VARCHAR(120) NOT NULL UNIQUE,
    phone VARCHAR(20) NOT NULL UNIQUE,
    city VARCHAR(60) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Create the accounts table to store each customer's bank accounts.
CREATE TABLE IF NOT EXISTS accounts (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    account_number VARCHAR(30) NOT NULL UNIQUE,
    account_type ENUM('Savings', 'Current') NOT NULL,
    balance DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    status ENUM('Active', 'Frozen', 'Closed') NOT NULL DEFAULT 'Active',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_account_balance CHECK (balance >= 0),
    CONSTRAINT fk_accounts_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create the devices table to store devices registered by customers.
CREATE TABLE IF NOT EXISTS devices (
    device_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    device_name VARCHAR(100) NOT NULL,
    device_type ENUM('Mobile', 'Laptop', 'Tablet', 'ATM', 'POS') NOT NULL,
    registration_date DATETIME NOT NULL,
    status ENUM('Active', 'Blocked') NOT NULL DEFAULT 'Active',
    CONSTRAINT fk_devices_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create the beneficiaries table to store saved payment recipients.
CREATE TABLE IF NOT EXISTS beneficiaries (
    beneficiary_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    beneficiary_account VARCHAR(30) NOT NULL,
    added_date DATETIME NOT NULL,
    status ENUM('Active', 'Removed') NOT NULL DEFAULT 'Active',
    CONSTRAINT uq_beneficiary_customer_account UNIQUE (customer_id, beneficiary_account),
    CONSTRAINT fk_beneficiaries_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create the transactions table to store all simulated payment activity.
CREATE TABLE IF NOT EXISTS `transactions` (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    sender_account_id INT NOT NULL,
    receiver_account_id INT NOT NULL,
    amount DECIMAL(14,2) NOT NULL,
    transaction_type ENUM('UPI', 'ATM', 'Card', 'NetBanking', 'Transfer') NOT NULL,
    transaction_time DATETIME NOT NULL,
    location VARCHAR(60) NOT NULL,
    device_id INT NOT NULL,
    status ENUM('Success', 'Failed', 'Pending') NOT NULL DEFAULT 'Pending',
    CONSTRAINT chk_transaction_amount CHECK (amount > 0),
    CONSTRAINT fk_transactions_sender
        FOREIGN KEY (sender_account_id) REFERENCES accounts(account_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_transactions_receiver
        FOREIGN KEY (receiver_account_id) REFERENCES accounts(account_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_transactions_device
        FOREIGN KEY (device_id) REFERENCES devices(device_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create the detection_rules table to store editable fraud-rule settings.
CREATE TABLE IF NOT EXISTS detection_rules (
    rule_id INT AUTO_INCREMENT PRIMARY KEY,
    rule_name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT NOT NULL,
    risk_points INT NOT NULL,
    threshold_value DECIMAL(14,2) NOT NULL,
    status ENUM('Active', 'Inactive') NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_rule_risk_points CHECK (risk_points >= 0),
    CONSTRAINT chk_rule_threshold CHECK (threshold_value >= 0)
) ENGINE=InnoDB;

-- Create the fraud_alerts table to store suspicious transaction alerts.
CREATE TABLE IF NOT EXISTS fraud_alerts (
    alert_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL,
    risk_score INT NOT NULL,
    detection_reason TEXT NOT NULL,
    severity ENUM('Low', 'Medium', 'High') NOT NULL,
    alert_status ENUM('New', 'Under Review', 'Reviewed', 'False Positive') NOT NULL DEFAULT 'New',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_alert_risk_score CHECK (risk_score >= 0),
    CONSTRAINT fk_alerts_transaction
        FOREIGN KEY (transaction_id) REFERENCES `transactions`(transaction_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create the alert_rule_hits table to link every alert to the rules that fired.
CREATE TABLE IF NOT EXISTS alert_rule_hits (
    hit_id INT AUTO_INCREMENT PRIMARY KEY,
    alert_id INT NOT NULL,
    rule_id INT NOT NULL,
    CONSTRAINT uq_alert_rule UNIQUE (alert_id, rule_id),
    CONSTRAINT fk_hits_alert
        FOREIGN KEY (alert_id) REFERENCES fraud_alerts(alert_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_hits_rule
        FOREIGN KEY (rule_id) REFERENCES detection_rules(rule_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;
