-- Select the FinWatch database before running basic queries.
USE finwatch_db;

-- Show every customer in alphabetical order.
SELECT customer_id, customer_name, city, email
FROM customers
ORDER BY customer_name;

-- Show active accounts with a balance above ₹100,000.
SELECT account_number, account_type, balance, status
FROM accounts
WHERE status = 'Active' AND balance > 100000
ORDER BY balance DESC;

-- Show the five most recent transactions.
SELECT transaction_id, amount, transaction_type, transaction_time, status
FROM `transactions`
ORDER BY transaction_time DESC
LIMIT 5;

-- Find customers whose names start with the letter A.
SELECT customer_id, customer_name, city
FROM customers
WHERE customer_name LIKE 'A%';

-- Show transactions with amounts between ₹5,000 and ₹20,000.
SELECT transaction_id, sender_account_id, receiver_account_id, amount
FROM `transactions`
WHERE amount BETWEEN 5000 AND 20000
ORDER BY amount DESC;

-- Show transactions made through UPI, Card, or Net Banking.
SELECT transaction_id, transaction_type, amount, status
FROM `transactions`
WHERE transaction_type IN ('UPI', 'Card', 'NetBanking');

-- Demonstrate UPDATE safely by rolling back the sample change.
START TRANSACTION;

-- Temporarily block a device so the UPDATE result can be checked.
UPDATE devices
SET status = 'Blocked'
WHERE device_id = 15;

-- Verify the temporary device-status update.
SELECT device_id, device_name, status
FROM devices
WHERE device_id = 15;

-- Undo the demonstration update to preserve the original sample data.
ROLLBACK;

-- Demonstrate DELETE safely by rolling back the sample change.
START TRANSACTION;

-- Temporarily delete one removed beneficiary record.
DELETE FROM beneficiaries
WHERE beneficiary_id = 14 AND status = 'Removed';

-- Verify that the beneficiary is temporarily absent.
SELECT beneficiary_id, beneficiary_account, status
FROM beneficiaries
WHERE beneficiary_id = 14;

-- Undo the demonstration delete to preserve the original sample data.
ROLLBACK;
