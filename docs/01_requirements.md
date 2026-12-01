Course - Data Base Management System 
Project Members - 1. Prathamesh Kiran Patil 
                  2. Omkar Rajendra Patil 
                  3. Parth Muley 
                  4. Ayush Shital Patil
Project Guide -  Dr Ranjeet Singh Suryawanshi 

# FinWatch – Requirements and Analysis

## Problem statement

Banks process many transactions from UPI, ATM/card, net banking, and core banking systems. Manually finding suspicious activity in this data is slow. FinWatch stores simulated banking data and uses clear SQL rules to identify transactions that may need an analyst's attention.

## Scope

The project has one shared MySQL 8 database and three application roles. A Python Tkinter desktop application simulates Net Banking, a native Android application simulates UPI banking, and a bank-administrator dashboard supports fraud investigation. All three use the same database data. SQL views, procedures, functions, triggers, joins, and aggregate queries provide all fraud analysis.

## Objectives

- Maintain correct banking relationships using keys and constraints.
- Insert and query realistic sample banking data.
- Detect suspicious patterns with editable, rule-based SQL logic.
- Calculate a risk score and create alerts for medium- and high-risk transactions.
- Provide a Net Banking desktop application with account, credit/debit, beneficiary, and transfer features.
- Provide an Android UPI application with UPI payment and transaction-history features.
- Provide a bank-administrator dashboard with fraud notifications, reports, and alert-review actions.
- Demonstrate core DBMS topics: normalization, DDL, DML, joins, aggregates, views, indexes, stored programs, and triggers.

## User roles and application modules

| Role | Application | Main features |
|---|---|---|
| Bank customer | Net Banking desktop app | Log in, view account balance, view credit/debit ledger, manage beneficiaries, and make Net Banking transfers. |
| Bank customer | Android UPI app | View linked account balance, make UPI payments, and view personal UPI transaction history. |
| Bank administrator / analyst | Administrator desktop dashboard | View fraud notifications, suspicious transactions, customer fraud scores, detection-rule results, and update alert-review status. |

## Technology stack

| Layer | Technology | Use in FinWatch |
|---|---|---|
| Database server | MySQL Server 8.x | Shared `finwatch_db` database. |
| Storage engine | InnoDB | Foreign keys, transactions, and reliable data storage. |
| Database tool | MySQL Workbench / MySQL CLI | Create and run SQL scripts; demonstrate queries and reports. |
| Database language | Plain SQL | Schema, constraints, indexes, queries, views, functions, procedures, triggers, and detection rules. |
| Net Banking app | Python 3 and Tkinter | Desktop customer interface. |
| Android UPI app | Kotlin and Android Studio | Native mobile UPI interface. |
| Administrator dashboard | Python 3 and Tkinter | Desktop bank-analyst interface. |
| Service/API layer | Python 3, Flask, mysql-connector-python | Safe application-to-database communication and procedure calls. |
| Android API client | Retrofit | Calls the service/API from the Android app. |
| Documentation | Markdown | Project report and technical documentation. |
| ER diagrams | Mermaid and DBML / dbdiagram.io | Database design diagrams. |

The service/API is not responsible for fraud decisions. It only forwards approved application requests to MySQL. Fraud detection, risk scoring, and alert creation remain SQL-only database functions.

## Main entities

| Entity | Purpose |
|---|---|
| customers | Stores the account holders and their home city. |
| accounts | Stores each bank account, balance, type, and status. |
| devices | Stores registered devices used by a customer. |
| beneficiaries | Stores recipients saved by a customer. |
| transactions | Stores money-transfer and payment activity. |
| detection_rules | Stores editable fraud-rule settings and risk points. |
| fraud_alerts | Stores suspicious-transaction alerts for investigation. |
| alert_rule_hits | Links an alert to every rule that caused it. |

## Functional requirements

1. A customer may own several accounts, devices, and beneficiaries.
2. Every transaction must have valid sender, receiver, and device references.
3. Accounts cannot hold a negative balance, and transactions must have a positive amount.
4. A transaction is checked against active detection rules.
5. A medium- or high-risk result creates a fraud alert with the reasons recorded.
6. The Net Banking desktop user can view their balances, credits, debits, beneficiaries, and transfers.
7. The Android UPI user can make a UPI payment and view their own UPI transaction history.
8. The administrator receives a visible notification for a new Medium- or High-severity fraud alert.
9. The administrator can review alerts, see the rules that fired, and change the alert status.
10. Reports must show open alerts, suspicious transactions, high-risk customers, daily alert counts, and rule effectiveness.
11. Rule settings must be changeable in `detection_rules` without changing procedure code.

## Non-functional requirements

- MySQL 8.x and InnoDB are used as the single shared database.
- SQL uses readable names and straightforward statements suitable for a second-year DBMS viva.
- Foreign keys, unique keys, checks, defaults, and indexes protect data quality and improve common queries.
- The supplied scripts must run in order from MySQL Workbench or MySQL CLI.
- The Net Banking application uses Python Tkinter and the Android UPI application uses native Kotlin/Android Studio. Both connect to the same MySQL database through a small, controlled application service/API layer.

## Assumptions

- This is an academic simulation; money values are INR and are not connected to a real bank.
- A transaction is entered only when the sender and receiver accounts are known.
- `location` is stored as a city name and compared with the sender customer's home city.
- A beneficiary account identifies the receiving account saved by a customer.
- A detection run normally creates at most one alert per transaction; all fired rules are saved in `alert_rule_hits`.
- Initial data is entered manually or in batch SQL inserts.
- Fraud notifications are in-app dashboard notifications, not SMS, email, or push notifications.
- The Android application must not directly expose MySQL credentials; a small API/service layer will call the MySQL procedures.

## Out of scope

- Machine learning, artificial intelligence, external fraud-scoring services, and AI libraries.
- Production-grade authentication, encryption/key management, real SMS/email/push notification services, and deployment to Google Play.
- Real-time payment gateway integration, encryption/key management, authentication, and real customer data.
- Automatic account freezing or money recovery. FinWatch creates alerts for human investigation.
