-- Select the existing database before adding Android UPI application support.
USE finwatch_db;

-- Store short-lived Android application tokens without storing a MySQL password on the phone.
CREATE TABLE IF NOT EXISTS mobile_sessions (
    session_token VARCHAR(100) PRIMARY KEY,
    customer_id INT NOT NULL,
    device_id INT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME NOT NULL,
    status ENUM('Active', 'Logged Out') NOT NULL DEFAULT 'Active',
    CONSTRAINT fk_mobile_sessions_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    CONSTRAINT fk_mobile_sessions_device FOREIGN KEY (device_id) REFERENCES devices(device_id),
    INDEX idx_mobile_sessions_customer (customer_id),
    INDEX idx_mobile_sessions_expiry (expires_at)
) ENGINE=InnoDB;

-- Recreate the ledger view so both web and Android statements include a payment reference.
CREATE OR REPLACE VIEW v_account_transaction_ledger AS
SELECT t.transaction_id, sender.account_id, c.customer_id, c.customer_name,
       sender.account_number, t.transaction_time, t.transaction_type,
       t.reference_no, COALESCE(t.receiver_name, t.receiver_account_number, 'Payment') AS description,
       t.location, t.amount + t.charges AS debit_amount, 0.00 AS credit_amount, t.status
FROM `transactions` AS t
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id
INNER JOIN customers AS c ON sender.customer_id = c.customer_id
UNION ALL
SELECT t.transaction_id, receiver.account_id, c.customer_id, c.customer_name,
       receiver.account_number, t.transaction_time, t.transaction_type,
       t.reference_no, COALESCE(t.remarks, sender.account_number, 'Payment received') AS description,
       t.location, 0.00 AS debit_amount, t.amount AS credit_amount, t.status
FROM `transactions` AS t
INNER JOIN accounts AS receiver ON t.receiver_account_id = receiver.account_id
INNER JOIN accounts AS sender ON t.sender_account_id = sender.account_id
INNER JOIN customers AS c ON receiver.customer_id = c.customer_id;

-- Verify that all ten website customers are available to the Android UPI application.
SELECT u.login_id, c.customer_id, c.customer_name, c.city
FROM website_users AS u
INNER JOIN customers AS c ON c.customer_id = u.customer_id
WHERE u.status = 'Active'
ORDER BY c.customer_id;
