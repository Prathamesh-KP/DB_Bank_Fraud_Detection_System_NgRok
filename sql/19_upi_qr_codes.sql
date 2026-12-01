-- Select the DB Bank database before adding UPI IDs for the ten demo customers.
USE finwatch_db;

-- Store one unique UPI ID for each bank customer.
CREATE TABLE IF NOT EXISTS customer_upi_ids (
    customer_id INT PRIMARY KEY,
    upi_id VARCHAR(120) NOT NULL UNIQUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status ENUM('Active', 'Blocked') NOT NULL DEFAULT 'Active',
    CONSTRAINT fk_customer_upi_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
) ENGINE=InnoDB;

-- Create readable DB Bank UPI IDs from the seeded customer names.
INSERT INTO customer_upi_ids (customer_id, upi_id, status)
SELECT customer_id, CONCAT(LOWER(REPLACE(customer_name, ' ', '.')), '@dbbank'), 'Active'
FROM customers
WHERE customer_id BETWEEN 1 AND 10
ON DUPLICATE KEY UPDATE upi_id = VALUES(upi_id), status = 'Active';

-- Verify the ten customer UPI IDs used in the QR-code demonstration.
SELECT c.customer_id, c.customer_name, u.upi_id
FROM customers AS c
INNER JOIN customer_upi_ids AS u ON u.customer_id = c.customer_id
ORDER BY c.customer_id;
