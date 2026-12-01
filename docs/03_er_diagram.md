# Entity Relationship Diagram

`alert_rule_hits` resolves the many-to-many relationship between fraud alerts and detection rules: one alert may result from several rules, and one rule may fire for many alerts.

```mermaid
erDiagram
    CUSTOMERS ||--o{ ACCOUNTS : owns
    CUSTOMERS ||--o{ DEVICES : registers
    CUSTOMERS ||--o{ BENEFICIARIES : saves
    ACCOUNTS ||--o{ TRANSACTIONS : sends
    ACCOUNTS ||--o{ TRANSACTIONS : receives
    DEVICES ||--o{ TRANSACTIONS : used_for
    TRANSACTIONS ||--o{ FRAUD_ALERTS : creates
    FRAUD_ALERTS ||--o{ ALERT_RULE_HITS : has
    DETECTION_RULES ||--o{ ALERT_RULE_HITS : fires_for

    CUSTOMERS {
        int customer_id PK
        varchar customer_name
        varchar email UK
        varchar phone UK
        varchar city
        datetime created_at
    }
    ACCOUNTS {
        int account_id PK
        int customer_id FK
        varchar account_number UK
        varchar account_type
        decimal balance
        varchar status
        datetime created_at
    }
    DEVICES {
        int device_id PK
        int customer_id FK
        varchar device_name
        varchar device_type
        datetime registration_date
        varchar status
    }
    BENEFICIARIES {
        int beneficiary_id PK
        int customer_id FK
        varchar beneficiary_account
        datetime added_date
        varchar status
    }
    TRANSACTIONS {
        int transaction_id PK
        int sender_account_id FK
        int receiver_account_id FK
        decimal amount
        varchar transaction_type
        datetime transaction_time
        varchar location
        int device_id FK
        varchar status
    }
    DETECTION_RULES {
        int rule_id PK
        varchar rule_name UK
        text description
        int risk_points
        decimal threshold_value
        varchar status
    }
    FRAUD_ALERTS {
        int alert_id PK
        int transaction_id FK
        int risk_score
        text detection_reason
        varchar severity
        varchar alert_status
        datetime created_at
    }
    ALERT_RULE_HITS {
        int hit_id PK
        int alert_id FK
        int rule_id FK
    }
```

Cardinality: `||--o{` means one on the left can relate to zero or many rows on the right. Transactions have two relationships to accounts: one sender account and one receiver account.
