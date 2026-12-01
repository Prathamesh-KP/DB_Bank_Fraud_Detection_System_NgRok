-- Select the existing DB Bank database before adding analyst-action audit records.
USE finwatch_db;

-- Record each decision made by a bank analyst without changing the fraud-alert history.
CREATE TABLE IF NOT EXISTS analyst_action_logs (
    action_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id INT NOT NULL,
    analyst_name VARCHAR(100) NOT NULL,
    action_name ENUM('Approved', 'Rejected', 'Reviewed', 'False Positive') NOT NULL,
    notes VARCHAR(250) NULL,
    action_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_analyst_action_transaction FOREIGN KEY (transaction_id) REFERENCES transactions(transaction_id),
    INDEX idx_analyst_action_transaction (transaction_id),
    INDEX idx_analyst_action_time (action_time)
) ENGINE=InnoDB;

-- Create a view of recent analyst decisions for the administrator dashboard.
CREATE OR REPLACE VIEW v_recent_analyst_actions AS
SELECT l.action_id, l.transaction_id, l.analyst_name, l.action_name, l.notes, l.action_time,
       t.reference_no, t.amount
FROM analyst_action_logs AS l
INNER JOIN transactions AS t ON t.transaction_id = l.transaction_id;

-- Verify the decision-audit view used by the analyst dashboard.
SELECT * FROM v_recent_analyst_actions ORDER BY action_time DESC;
