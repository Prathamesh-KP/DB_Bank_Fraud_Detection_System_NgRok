"""FinWatch application API.

This API only sends requests to MySQL tables, views, and procedures.
Fraud scoring and fraud alerts remain SQL-only database responsibilities.
"""

import os
from datetime import date, datetime
from decimal import Decimal

import mysql.connector
from flask import Flask, jsonify, request


# Create the Flask application used by the desktop and Android clients.
app = Flask(__name__)


# Read database settings from environment variables instead of storing passwords in code.
DB_CONFIG = {
    "host": os.getenv("FINWATCH_DB_HOST", "127.0.0.1"),
    "port": int(os.getenv("FINWATCH_DB_PORT", "3306")),
    "database": os.getenv("FINWATCH_DB_NAME", "finwatch_db"),
    "user": os.getenv("FINWATCH_DB_USER", "root"),
    "password": os.getenv("FINWATCH_DB_PASSWORD", ""),
}


# Convert MySQL decimal and date values into JSON-safe values.
def json_value(value):
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, datetime):
        return value.isoformat(sep=" ")
    if isinstance(value, date):
        return value.isoformat()
    return value


# Convert a list of MySQL dictionary rows into JSON-safe dictionaries.
def json_rows(rows):
    return [{key: json_value(value) for key, value in row.items()} for row in rows]


# Open one MySQL connection for the current API request.
def get_connection():
    return mysql.connector.connect(**DB_CONFIG)


# Run a SELECT query and return all rows as dictionaries.
def fetch_rows(query, values=()):
    connection = get_connection()
    cursor = connection.cursor(dictionary=True)
    try:
        cursor.execute(query, values)
        return json_rows(cursor.fetchall())
    finally:
        cursor.close()
        connection.close()


# Return a readable JSON response for invalid client input.
def bad_request(message):
    return jsonify({"success": False, "message": message}), 400


# Confirm that an account belongs to the customer using the application.
def customer_owns_account(cursor, customer_id, account_id):
    cursor.execute(
        "SELECT account_id FROM accounts WHERE account_id = %s AND customer_id = %s",
        (account_id, customer_id),
    )
    return cursor.fetchone() is not None


# Confirm that a device belongs to the customer using the application.
def customer_owns_device(cursor, customer_id, device_id):
    cursor.execute(
        "SELECT device_id FROM devices WHERE device_id = %s AND customer_id = %s AND status = 'Active'",
        (device_id, customer_id),
    )
    return cursor.fetchone() is not None


# Return a simple response that proves the API can reach MySQL.
@app.get("/api/health")
def health_check():
    rows = fetch_rows("SELECT DATABASE() AS database_name, NOW() AS server_time")
    return jsonify({"success": True, "database": rows[0]})


# Return customers for the desktop application's demonstration login selector.
@app.get("/api/customers")
def customers():
    rows = fetch_rows(
        "SELECT customer_id, customer_name, city FROM customers ORDER BY customer_name"
    )
    return jsonify({"success": True, "customers": rows})


# Return all accounts that belong to one customer.
@app.get("/api/customers/<int:customer_id>/accounts")
def customer_accounts(customer_id):
    rows = fetch_rows(
        """SELECT account_id, account_number, account_type, balance, status, created_at
           FROM accounts WHERE customer_id = %s ORDER BY account_id""",
        (customer_id,),
    )
    return jsonify({"success": True, "accounts": rows})


# Return debit and credit entries for one customer account.
@app.get("/api/accounts/<int:account_id>/ledger")
def account_ledger(account_id):
    rows = fetch_rows(
        """SELECT transaction_id, account_id, customer_id, customer_name, account_number,
                  transaction_time, transaction_type, location, debit_amount, credit_amount, status
           FROM v_account_transaction_ledger
           WHERE account_id = %s ORDER BY transaction_time DESC, transaction_id DESC""",
        (account_id,),
    )
    return jsonify({"success": True, "ledger": rows})


# Return active and removed beneficiaries saved by one customer.
@app.get("/api/customers/<int:customer_id>/beneficiaries")
def customer_beneficiaries(customer_id):
    rows = fetch_rows(
        """SELECT b.beneficiary_id, b.beneficiary_account, a.account_id AS receiver_account_id,
                  b.added_date, b.status
           FROM beneficiaries AS b
           LEFT JOIN accounts AS a ON b.beneficiary_account = a.account_number
           WHERE b.customer_id = %s ORDER BY b.added_date DESC""",
        (customer_id,),
    )
    return jsonify({"success": True, "beneficiaries": rows})


# Return devices registered by one customer.
@app.get("/api/customers/<int:customer_id>/devices")
def customer_devices(customer_id):
    rows = fetch_rows(
        """SELECT device_id, device_name, device_type, registration_date, status
           FROM devices WHERE customer_id = %s ORDER BY registration_date DESC""",
        (customer_id,),
    )
    return jsonify({"success": True, "devices": rows})


# Create a payment through the MySQL procedure and then run SQL fraud analysis.
def create_payment(required_type=None):
    data = request.get_json(silent=True) or {}
    required_fields = [
        "customer_id", "sender_account_id", "receiver_account_id", "amount",
        "transaction_time", "location", "device_id",
    ]
    missing_fields = [field for field in required_fields if field not in data]
    if missing_fields:
        return bad_request("Missing fields: " + ", ".join(missing_fields))

    transaction_type = required_type or data.get("transaction_type")
    allowed_types = {"UPI", "ATM", "Card", "NetBanking", "Transfer"}
    if transaction_type not in allowed_types:
        return bad_request("transaction_type must be UPI, ATM, Card, NetBanking, or Transfer")

    try:
        amount = Decimal(str(data["amount"]))
        if amount <= 0:
            return bad_request("amount must be greater than zero")
    except Exception:
        return bad_request("amount must be a valid number")

    connection = get_connection()
    cursor = connection.cursor(dictionary=True)
    try:
        if not customer_owns_account(cursor, data["customer_id"], data["sender_account_id"]):
            return bad_request("The sender account does not belong to this customer")
        if not customer_owns_device(cursor, data["customer_id"], data["device_id"]):
            return bad_request("The device is not an active device for this customer")

        # Call the MySQL procedure that validates balance and inserts a successful transaction.
        cursor.callproc(
            "add_transaction",
            [
                data["sender_account_id"], data["receiver_account_id"], amount,
                transaction_type, data["transaction_time"], data["location"], data["device_id"],
            ],
        )
        cursor.execute("SELECT LAST_INSERT_ID() AS transaction_id")
        transaction_id = cursor.fetchone()["transaction_id"]

        # Call the MySQL procedure that applies rule-based fraud detection.
        cursor.callproc("analyze_transaction", [transaction_id])
        connection.commit()

        cursor.execute(
            """SELECT l.transaction_id, l.risk_score, l.severity,
                      a.alert_id, a.detection_reason, a.alert_status
               FROM transaction_analysis_logs AS l
               LEFT JOIN fraud_alerts AS a ON l.transaction_id = a.transaction_id
               WHERE l.transaction_id = %s""",
            (transaction_id,),
        )
        result = json_rows(cursor.fetchall())[0]
        return jsonify({"success": True, "transaction": result}), 201
    except mysql.connector.Error as error:
        connection.rollback()
        return bad_request(error.msg)
    finally:
        cursor.close()
        connection.close()


# Create a general payment where the client selects a permitted banking channel.
@app.post("/api/transactions")
def create_general_transaction():
    return create_payment()


# Create a Net Banking payment while forcing the NetBanking transaction type.
@app.post("/api/netbanking/transfers")
def create_netbanking_transfer():
    return create_payment("NetBanking")


# Create a UPI payment while forcing the UPI transaction type.
@app.post("/api/upi/payments")
def create_upi_payment():
    return create_payment("UPI")


# Return suspicious transactions belonging to one customer.
@app.get("/api/customers/<int:customer_id>/fraud-alerts")
def customer_fraud_alerts(customer_id):
    rows = fetch_rows(
        """SELECT * FROM v_suspicious_transactions
           WHERE customer_id = %s ORDER BY risk_score DESC, transaction_time DESC""",
        (customer_id,),
    )
    return jsonify({"success": True, "alerts": rows})


# Return alerts that need administrator investigation.
@app.get("/api/admin/open-alerts")
def admin_open_alerts():
    return jsonify({"success": True, "alerts": fetch_rows("SELECT * FROM v_open_alerts ORDER BY risk_score DESC")})


# Return customer-level risk scores for the administrator dashboard.
@app.get("/api/admin/high-risk-customers")
def admin_high_risk_customers():
    return jsonify({"success": True, "customers": fetch_rows("SELECT * FROM v_high_risk_customers ORDER BY total_fraud_score DESC")})


# Return every alert with transaction and customer information for investigation.
@app.get("/api/admin/suspicious-transactions")
def admin_suspicious_transactions():
    return jsonify({"success": True, "transactions": fetch_rows("SELECT * FROM v_suspicious_transactions ORDER BY risk_score DESC")})


# Return how often each detection rule has fired.
@app.get("/api/admin/rule-effectiveness")
def admin_rule_effectiveness():
    return jsonify({"success": True, "rules": fetch_rows("SELECT * FROM v_rule_effectiveness ORDER BY times_fired DESC")})


# Return alert counts by review status for the administrator dashboard.
@app.get("/api/admin/alert-review-status")
def admin_alert_review_status():
    return jsonify({"success": True, "summary": fetch_rows("SELECT * FROM v_alert_review_status")})


# Update an alert status and allow the review trigger to create its audit-log row.
@app.patch("/api/admin/alerts/<int:alert_id>")
def update_alert_status(alert_id):
    data = request.get_json(silent=True) or {}
    alert_status = data.get("alert_status")
    allowed_statuses = {"New", "Under Review", "Reviewed", "False Positive"}
    if alert_status not in allowed_statuses:
        return bad_request("alert_status must be New, Under Review, Reviewed, or False Positive")

    connection = get_connection()
    cursor = connection.cursor()
    try:
        cursor.execute("SELECT alert_id FROM fraud_alerts WHERE alert_id = %s", (alert_id,))
        if cursor.fetchone() is None:
            return bad_request("Alert not found")
        if alert_status == "Reviewed":
            # Use the required MySQL procedure for the common Reviewed action.
            cursor.callproc("mark_alert_reviewed", [alert_id])
        else:
            cursor.execute("UPDATE fraud_alerts SET alert_status = %s WHERE alert_id = %s", (alert_status, alert_id))
        connection.commit()
        return jsonify({"success": True, "alert_id": alert_id, "alert_status": alert_status})
    except mysql.connector.Error as error:
        connection.rollback()
        return bad_request(error.msg)
    finally:
        cursor.close()
        connection.close()


# Return JSON for unexpected MySQL errors raised by read-only endpoints.
@app.errorhandler(mysql.connector.Error)
def handle_mysql_error(error):
    return bad_request(error.msg)


# Start the local development server for the FinWatch applications.
if __name__ == "__main__":
    api_port = int(os.getenv("FINWATCH_API_PORT", "5000"))
    app.run(host="127.0.0.1", port=api_port, debug=True)
