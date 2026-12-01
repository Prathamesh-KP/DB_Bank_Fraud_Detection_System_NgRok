# Schema Design

Database name: `finwatch_db`  
Storage engine: InnoDB  
Money type: `DECIMAL(14,2)` (never `FLOAT`, to avoid rounding errors)

## Tables and columns

### `customers`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| customer_id | INT | PK, AUTO_INCREMENT | Customer identifier. |
| customer_name | VARCHAR(100) | NOT NULL | Customer's full name. |
| email | VARCHAR(120) | NOT NULL, UNIQUE | Customer email. |
| phone | VARCHAR(20) | NOT NULL, UNIQUE | Customer mobile number. |
| city | VARCHAR(60) | NOT NULL | Customer's home city. |
| created_at | DATETIME | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Record creation time. |

### `accounts`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| account_id | INT | PK, AUTO_INCREMENT | Account identifier. |
| customer_id | INT | NOT NULL, FK to customers | Account owner. |
| account_number | VARCHAR(30) | NOT NULL, UNIQUE | Bank account number. |
| account_type | ENUM('Savings','Current') | NOT NULL | Type of account. |
| balance | DECIMAL(14,2) | NOT NULL, CHECK balance >= 0 | Current available balance. |
| status | ENUM('Active','Frozen','Closed') | NOT NULL, DEFAULT 'Active' | Account availability. |
| created_at | DATETIME | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Record creation time. |

### `devices`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| device_id | INT | PK, AUTO_INCREMENT | Device identifier. |
| customer_id | INT | NOT NULL, FK to customers | Registered customer. |
| device_name | VARCHAR(100) | NOT NULL | Example: Rahul's iPhone. |
| device_type | ENUM('Mobile','Laptop','Tablet','ATM','POS') | NOT NULL | Device category. |
| registration_date | DATETIME | NOT NULL | When the device was registered. |
| status | ENUM('Active','Blocked') | NOT NULL, DEFAULT 'Active' | Whether use is allowed. |

### `beneficiaries`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| beneficiary_id | INT | PK, AUTO_INCREMENT | Beneficiary identifier. |
| customer_id | INT | NOT NULL, FK to customers | Customer who saved the beneficiary. |
| beneficiary_account | VARCHAR(30) | NOT NULL | Saved recipient account number. |
| added_date | DATETIME | NOT NULL | When it was added. |
| status | ENUM('Active','Removed') | NOT NULL, DEFAULT 'Active' | Whether it can be used. |

### `transactions`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| transaction_id | INT | PK, AUTO_INCREMENT | Transaction identifier. |
| sender_account_id | INT | NOT NULL, FK to accounts | Account paying money. |
| receiver_account_id | INT | NOT NULL, FK to accounts | Account receiving money. |
| amount | DECIMAL(14,2) | NOT NULL, CHECK amount > 0 | INR amount. |
| transaction_type | ENUM('UPI','ATM','Card','NetBanking','Transfer') | NOT NULL | Payment channel. |
| transaction_time | DATETIME | NOT NULL | When the transaction happened. |
| location | VARCHAR(60) | NOT NULL | City where it occurred. |
| device_id | INT | NOT NULL, FK to devices | Device used. |
| status | ENUM('Success','Failed','Pending') | NOT NULL, DEFAULT 'Pending' | Processing result. |

### `detection_rules`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| rule_id | INT | PK, AUTO_INCREMENT | Rule identifier. |
| rule_name | VARCHAR(100) | NOT NULL, UNIQUE | Human-readable rule name. |
| description | TEXT | NOT NULL | What the rule detects. |
| risk_points | INT | NOT NULL, CHECK risk_points >= 0 | Score added if the rule fires. |
| threshold_value | DECIMAL(14,2) | NOT NULL, CHECK threshold_value >= 0 | Editable rule threshold. |
| status | ENUM('Active','Inactive') | NOT NULL, DEFAULT 'Active' | Whether analysis uses the rule. |

### `fraud_alerts`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| alert_id | INT | PK, AUTO_INCREMENT | Alert identifier. |
| transaction_id | INT | NOT NULL, FK to transactions | Suspicious transaction. |
| risk_score | INT | NOT NULL, CHECK risk_score >= 0 | Total score. |
| detection_reason | TEXT | NOT NULL | Readable summary of matched rules. |
| severity | ENUM('Low','Medium','High') | NOT NULL | Score band. |
| alert_status | ENUM('New','Under Review','Reviewed','False Positive') | NOT NULL, DEFAULT 'New' | Analyst workflow state. |
| created_at | DATETIME | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Alert creation time. |

### `alert_rule_hits`

| Column | Type | Rules | Meaning |
|---|---|---|---|
| hit_id | INT | PK, AUTO_INCREMENT | Link identifier. |
| alert_id | INT | NOT NULL, FK to fraud_alerts | The alert that fired. |
| rule_id | INT | NOT NULL, FK to detection_rules | The matching rule. |

An additional `UNIQUE(alert_id, rule_id)` constraint will prevent a rule being saved twice for the same alert.

### Analysis audit tables

`transaction_analysis_logs` stores one completed analysis per transaction, including Low-risk results that do not create alerts. `transaction_rule_hits` stores every individual rule match. These small audit tables allow the system to avoid duplicate analysis and make `v_rule_effectiveness` count every rule firing, not only rules associated with alerts.

## Relationships and deletion policy

| Parent | Child | Relationship | Planned foreign-key action |
|---|---|---|---|
| customers | accounts, devices, beneficiaries | 1:M | RESTRICT deletes to preserve bank history. |
| accounts | transactions | 1:M as sender and 1:M as receiver | RESTRICT deletes. |
| devices | transactions | 1:M | RESTRICT deletes. |
| transactions | fraud_alerts | 1:M | RESTRICT deletes. |
| fraud_alerts | alert_rule_hits | 1:M | CASCADE deletes of a manually removed alert. |
| detection_rules | alert_rule_hits | 1:M | RESTRICT deletes so audit evidence is retained. |

## Why `alert_rule_hits` is needed

An alert can be caused by several rules, such as a high-value payment at night from a new device. A rule can also cause many alerts. Storing multiple rule columns or a comma-separated rule list in `fraud_alerts` would break normalization. `alert_rule_hits` stores one alert-rule match per row, so the many-to-many relationship is normalized and easy to report.

## Normalization

### First normal form (1NF)

Each table has a primary key, each column holds one atomic value, and there are no repeating columns such as `rule_1`, `rule_2`, or `device_1`. Multiple fired rules are rows in `alert_rule_hits`.

### Second normal form (2NF)

All non-key columns describe the full primary key of their table. For example, account details depend on `account_id`, and alert-rule matches depend on their individual link row. The unique `(alert_id, rule_id)` pair is an extra rule against duplicate matches, not a place for unrelated data.

### Third normal form (3NF)

Details are stored once in their own subject table: customer city is in `customers`, account balance/status are in `accounts`, and configurable scoring values are in `detection_rules`. `fraud_alerts` stores the result of analysis, not copies of rule descriptions or customer details. This reduces update anomalies.

## Planned indexes

Primary and unique keys create indexes automatically. Separate indexes will be created on `transactions.sender_account_id`, `transactions.transaction_time`, `transactions.device_id`, and `fraud_alerts.risk_score` because detection and report queries use them frequently.

## Application-layer data access

The two customer applications and the administrator dashboard share this schema. The Net Banking desktop app and Android UPI app only read their logged-in customer's accounts and transactions and call the `add_transaction` procedure for payments. The administrator application uses reporting views and `mark_alert_reviewed` to investigate alerts.

Credit and debit do not need separate columns in `transactions`: for a selected account, it is a debit when the account is `sender_account_id` and a credit when it is `receiver_account_id`. A reporting view will display this in a user-friendly ledger format.

New alert notifications are derived from `fraud_alerts` where `alert_status = 'New'` and severity is Medium or High. This avoids duplicating notification data while allowing the administrator dashboard to refresh and show new alerts.
