-- Select the existing FinWatch database before adding website demo users.
USE finwatch_db;

-- Create website login records linked one-to-one with seeded bank customers.
CREATE TABLE IF NOT EXISTS website_users (
    customer_id INT PRIMARY KEY,
    login_id VARCHAR(50) NOT NULL UNIQUE,
    password_hash CHAR(64) NOT NULL,
    status ENUM('Active', 'Blocked') NOT NULL DEFAULT 'Active',
    CONSTRAINT fk_website_users_customer
        FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Insert ten customer website users; SHA2 stores a simple demonstration password hash.
INSERT INTO website_users (customer_id, login_id, password_hash, status) VALUES
(1, 'CUST001', SHA2('Maze@001', 256), 'Active'),
(2, 'CUST002', SHA2('Maze@002', 256), 'Active'),
(3, 'CUST003', SHA2('Maze@003', 256), 'Active'),
(4, 'CUST004', SHA2('Maze@004', 256), 'Active'),
(5, 'CUST005', SHA2('Maze@005', 256), 'Active'),
(6, 'CUST006', SHA2('Maze@006', 256), 'Active'),
(7, 'CUST007', SHA2('Maze@007', 256), 'Active'),
(8, 'CUST008', SHA2('Maze@008', 256), 'Active'),
(9, 'CUST009', SHA2('Maze@009', 256), 'Active'),
(10, 'CUST010', SHA2('Maze@010', 256), 'Active')
ON DUPLICATE KEY UPDATE password_hash = VALUES(password_hash), status = 'Active';

-- Add person-to-person saved beneficiaries for the ten seeded customers.
INSERT INTO beneficiaries (customer_id, beneficiary_name, nickname, beneficiary_account, ifsc, bank_name, added_date, status) VALUES
(1, 'Priya Deshmukh', 'Priya', 'FW100003', 'FINW0000001', 'Maze Bank', '2026-10-01 10:00:00', 'Active'),
(2, 'Amit Patel', 'Amit', 'FW100004', 'FINW0000001', 'Maze Bank', '2026-10-02 10:00:00', 'Active'),
(3, 'Sneha Reddy', 'Sneha', 'FW100005', 'FINW0000001', 'Maze Bank', '2026-10-03 10:00:00', 'Active'),
(4, 'Vikram Singh', 'Vikram', 'FW100007', 'FINW0000001', 'Maze Bank', '2026-10-04 10:00:00', 'Active'),
(5, 'Ananya Iyer', 'Ananya', 'FW100008', 'FINW0000001', 'Maze Bank', '2026-10-05 10:00:00', 'Active'),
(6, 'Rohan Kulkarni', 'Rohan', 'FW100009', 'FINW0000001', 'Maze Bank', '2026-10-06 10:00:00', 'Active'),
(7, 'Kavya Nair', 'Kavya', 'FW100011', 'FINW0000001', 'Maze Bank', '2026-10-07 10:00:00', 'Active'),
(8, 'Arjun Mehta', 'Arjun', 'FW100012', 'FINW0000001', 'Maze Bank', '2026-10-08 10:00:00', 'Active'),
(9, 'Neha Verma', 'Neha', 'FW100014', 'FINW0000001', 'Maze Bank', '2026-10-09 10:00:00', 'Active'),
(10, 'Rahul Sharma', 'Rahul', 'FW100001', 'FINW0000001', 'Maze Bank', '2026-10-10 10:00:00', 'Active')
ON DUPLICATE KEY UPDATE beneficiary_name = VALUES(beneficiary_name), nickname = VALUES(nickname),
    ifsc = VALUES(ifsc), bank_name = VALUES(bank_name), status = 'Active';

-- Verify the ten website users and their linked customer records.
SELECT u.login_id, c.customer_id, c.customer_name, c.city, u.status
FROM website_users AS u
INNER JOIN customers AS c ON u.customer_id = c.customer_id
ORDER BY u.customer_id;
