-- Select the FinWatch database before running advanced queries.
USE finwatch_db;

-- Use INNER JOIN to show successful transactions with sender and receiver names.
SELECT t.transaction_id, sender.customer_name AS sender_name,
       receiver.customer_name AS receiver_name, t.amount, t.transaction_type
FROM `transactions` AS t
INNER JOIN accounts AS sender_account ON t.sender_account_id = sender_account.account_id
INNER JOIN customers AS sender ON sender_account.customer_id = sender.customer_id
INNER JOIN accounts AS receiver_account ON t.receiver_account_id = receiver_account.account_id
INNER JOIN customers AS receiver ON receiver_account.customer_id = receiver.customer_id
WHERE t.status = 'Success'
ORDER BY t.amount DESC;

-- Use LEFT JOIN to show every customer, including customers without beneficiaries.
SELECT c.customer_id, c.customer_name, b.beneficiary_account, b.status
FROM customers AS c
LEFT JOIN beneficiaries AS b ON c.customer_id = b.customer_id
ORDER BY c.customer_name;

-- Use GROUP BY and HAVING to find accounts with at least four sent transactions.
SELECT a.account_number, COUNT(t.transaction_id) AS sent_transaction_count,
       SUM(t.amount) AS total_sent_amount
FROM accounts AS a
INNER JOIN `transactions` AS t ON a.account_id = t.sender_account_id
WHERE t.status = 'Success'
GROUP BY a.account_id, a.account_number
HAVING COUNT(t.transaction_id) >= 4
ORDER BY total_sent_amount DESC;

-- Use a subquery to find transactions above the overall successful-transaction average.
SELECT transaction_id, sender_account_id, amount, transaction_type
FROM `transactions`
WHERE status = 'Success'
  AND amount > (
      SELECT AVG(amount)
      FROM `transactions`
      WHERE status = 'Success'
  )
ORDER BY amount DESC;

-- Use aggregate functions to summarize successful and failed transactions.
SELECT COUNT(*) AS total_transactions,
       SUM(CASE WHEN status = 'Success' THEN 1 ELSE 0 END) AS successful_transactions,
       SUM(CASE WHEN status = 'Failed' THEN 1 ELSE 0 END) AS failed_transactions,
       ROUND(AVG(amount), 2) AS average_amount,
       MAX(amount) AS highest_amount,
       MIN(amount) AS lowest_amount
FROM `transactions`;

-- Use CASE to label every transaction by its amount range.
SELECT transaction_id, amount,
       CASE
           WHEN amount > 50000 THEN 'High Value'
           WHEN amount >= 10000 THEN 'Medium Value'
           ELSE 'Regular Value'
       END AS amount_category
FROM `transactions`
ORDER BY amount DESC;
