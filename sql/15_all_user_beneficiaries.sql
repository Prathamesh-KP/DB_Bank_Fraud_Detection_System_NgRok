-- Select the existing FinWatch database before building all customer beneficiary lists.
USE finwatch_db;

-- Add every other customer's first account as an active internal beneficiary.
INSERT INTO beneficiaries (
    customer_id, beneficiary_name, nickname, beneficiary_account,
    ifsc, bank_name, added_date, status
)
SELECT sender.customer_id,
       receiver.customer_name,
       SUBSTRING_INDEX(receiver.customer_name, ' ', 1),
       receiver.account_number,
       receiver.ifsc,
       'DB Bank',
       '2026-01-01 09:00:00',
       'Active'
FROM customers AS sender
INNER JOIN (
    SELECT a.customer_id, a.account_number, a.ifsc, c.customer_name
    FROM accounts AS a
    INNER JOIN customers AS c ON a.customer_id = c.customer_id
    WHERE a.account_id IN (
        SELECT MIN(account_id)
        FROM accounts
        GROUP BY customer_id
    )
) AS receiver ON sender.customer_id <> receiver.customer_id
ON DUPLICATE KEY UPDATE
    beneficiary_name = VALUES(beneficiary_name),
    nickname = VALUES(nickname),
    ifsc = VALUES(ifsc),
    bank_name = VALUES(bank_name),
    status = 'Active';

-- Verify that each demo user has the nine other primary customer accounts available.
SELECT c.customer_id, c.customer_name, COUNT(b.beneficiary_id) AS active_beneficiary_count
FROM customers AS c
LEFT JOIN beneficiaries AS b ON c.customer_id = b.customer_id AND b.status = 'Active'
GROUP BY c.customer_id, c.customer_name
ORDER BY c.customer_id;
