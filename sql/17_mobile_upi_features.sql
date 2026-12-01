-- Select the DB Bank database before adding mobile payment-request support.
USE finwatch_db;

-- Store a simple customer-to-customer money request created from the Android UPI app.
CREATE TABLE IF NOT EXISTS upi_payment_requests (
    request_id INT AUTO_INCREMENT PRIMARY KEY,
    requester_customer_id INT NOT NULL,
    receiver_customer_id INT NOT NULL,
    amount DECIMAL(14,2) NOT NULL,
    remarks VARCHAR(200) NULL,
    request_status ENUM('New', 'Paid', 'Declined') NOT NULL DEFAULT 'New',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_upi_request_amount CHECK (amount > 0),
    CONSTRAINT fk_upi_request_requester FOREIGN KEY (requester_customer_id) REFERENCES customers(customer_id),
    CONSTRAINT fk_upi_request_receiver FOREIGN KEY (receiver_customer_id) REFERENCES customers(customer_id),
    INDEX idx_upi_request_receiver (receiver_customer_id, request_status)
) ENGINE=InnoDB;

-- Verify that each mobile user can use the other nine customer accounts as beneficiaries.
SELECT c.customer_id, c.customer_name, COUNT(b.beneficiary_id) AS saved_beneficiaries
FROM customers AS c
LEFT JOIN beneficiaries AS b ON b.customer_id = c.customer_id AND b.status = 'Active'
GROUP BY c.customer_id, c.customer_name
ORDER BY c.customer_id;
