-- Select the FinWatch database before creating views.
USE finwatch_db;

-- Create a view showing each customer's account count and total balance.
CREATE OR REPLACE VIEW customer_account_summary AS
SELECT c.customer_id, c.customer_name, c.city,
       COUNT(a.account_id) AS account_count,
       COALESCE(SUM(a.balance), 0) AS total_balance
FROM customers AS c
LEFT JOIN accounts AS a ON c.customer_id = a.customer_id
GROUP BY c.customer_id, c.customer_name, c.city;

-- Create a view showing successful transactions above ₹50,000.
CREATE OR REPLACE VIEW high_value_transactions AS
SELECT t.transaction_id, sender.customer_name AS sender_name,
       receiver.customer_name AS receiver_name, t.amount,
       t.transaction_type, t.transaction_time, t.location
FROM `transactions` AS t
INNER JOIN accounts AS sender_account ON t.sender_account_id = sender_account.account_id
INNER JOIN customers AS sender ON sender_account.customer_id = sender.customer_id
INNER JOIN accounts AS receiver_account ON t.receiver_account_id = receiver_account.account_id
INNER JOIN customers AS receiver ON receiver_account.customer_id = receiver.customer_id
WHERE t.amount > 50000 AND t.status = 'Success';

-- Create a view showing transactions made between midnight and 5 AM.
CREATE OR REPLACE VIEW night_transactions AS
SELECT t.transaction_id, c.customer_name, a.account_number, t.amount,
       t.transaction_type, t.transaction_time, t.location, t.status
FROM `transactions` AS t
INNER JOIN accounts AS a ON t.sender_account_id = a.account_id
INNER JOIN customers AS c ON a.customer_id = c.customer_id
WHERE HOUR(t.transaction_time) BETWEEN 0 AND 4;

-- Verify the customer account summary view.
SELECT * FROM customer_account_summary;

-- Verify the high-value transaction view.
SELECT * FROM high_value_transactions;

-- Verify the night-transaction view.
SELECT * FROM night_transactions;
