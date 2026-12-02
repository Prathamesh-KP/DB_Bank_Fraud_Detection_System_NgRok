"""FinWatch Framework browser-based Net Banking portal."""
import csv, hashlib, io, re, secrets
from datetime import datetime, timedelta
from decimal import Decimal
from functools import wraps
from flask import Flask, flash, jsonify, redirect, render_template, request, session, url_for, Response
import mysql.connector
from config import APP_HOST, SECRET_KEY
from db import fetch_all, fetch_one, get_connection

app = Flask(__name__)
app.secret_key = SECRET_KEY
app.permanent_session_lifetime = timedelta(minutes=10)
app.config["PROPAGATE_EXCEPTIONS"] = False

def inr(value):
    value = Decimal(value or 0); text = f"{value:.2f}"; whole, fraction = text.split(".")
    sign = "-" if whole.startswith("-") else ""; whole = whole.lstrip("-")
    if len(whole) > 3:
        tail, head = whole[-3:], whole[:-3]; groups = []
        while head: groups.append(head[-2:]); head = head[:-2]
        whole = ",".join(reversed(groups)) + "," + tail
    return f"₹{sign}{whole}.{fraction}"
app.jinja_env.filters["inr"] = inr

def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if "customer_id" not in session: return redirect(url_for("login"))
        last = session.get("last_activity")
        if last and datetime.utcnow() - datetime.fromisoformat(last) > timedelta(minutes=10):
            session.clear(); flash("You were logged out after 10 minutes of inactivity.", "warning"); return redirect(url_for("login"))
        session["last_activity"] = datetime.utcnow().isoformat(); return view(*args, **kwargs)
    return wrapped

# Protect bank-side routes with a separate analyst session.
def analyst_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if "analyst_name" not in session:
            return redirect(url_for("analyst_login"))
        last = session.get("analyst_last_activity")
        if last and datetime.utcnow() - datetime.fromisoformat(last) > timedelta(minutes=10):
            session.clear(); flash("Analyst session expired after 10 minutes of inactivity.", "warning")
            return redirect(url_for("analyst_login"))
        session["analyst_last_activity"] = datetime.utcnow().isoformat()
        return view(*args, **kwargs)
    return wrapped

def current_customer(): return fetch_one("SELECT * FROM customers WHERE customer_id=%s", (session["customer_id"],))
def account_rows(): return fetch_all("SELECT * FROM v_account_summary WHERE customer_id=%s ORDER BY account_id", (session["customer_id"],))
def masked(number): return "XXXXXX" + str(number)[-4:]

# Read a Bearer token created by the Android demo app and return its active session.
def mobile_session():
    token = request.headers.get("Authorization", "").removeprefix("Bearer ").strip()
    if not token:
        return None
    return fetch_one("""SELECT ms.customer_id, ms.device_id, c.customer_name, c.city
        FROM mobile_sessions AS ms INNER JOIN customers AS c ON c.customer_id = ms.customer_id
        WHERE ms.session_token=%s AND ms.status='Active' AND ms.expires_at > NOW()""", (token,))

# Return a consistent JSON error to the Android application.
def mobile_error(message, status=400):
    return jsonify({"success": False, "message": message}), status

@app.context_processor
def inject_layout(): return {"viewer": session.get("login_id"), "mask": masked}

@app.route("/")
def root():
    session.clear()
    return redirect(url_for("login"))

@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "").strip(); password = request.form.get("password", "")
        customer = fetch_one("""SELECT c.* FROM website_users AS u
            INNER JOIN customers AS c ON u.customer_id = c.customer_id
            WHERE u.login_id = %s AND u.password_hash = SHA2(%s, 256) AND u.status = 'Active'""", (username, password))
        if not customer:
            flash("Invalid Customer ID or password. Use one of the supplied demo accounts.", "error")
            return render_template("login.html")
        agent = request.headers.get("User-Agent", "Browser")[:100]
        connection = get_connection(); cursor = connection.cursor()
        try:
            cursor.execute("SELECT device_id FROM devices WHERE customer_id=%s AND device_name=%s", (customer["customer_id"], agent)); row = cursor.fetchone()
            if row: device_id = row[0]
            else:
                cursor.execute("INSERT INTO devices(customer_id,device_name,device_type,registration_date,status) VALUES(%s,%s,'Laptop',NOW(),'Active')", (customer["customer_id"], agent)); device_id = cursor.lastrowid
            connection.commit()
        finally: cursor.close(); connection.close()
        session.clear(); session["pending_customer_id"] = customer["customer_id"]; session["pending_login_id"] = username; session["pending_device_id"] = device_id; session["last_activity"] = datetime.utcnow().isoformat()
        return redirect(url_for("otp", purpose="login"))
    return render_template("login.html")

@app.route("/otp", methods=["GET", "POST"])
def otp():
    if request.method == "POST":
        code = request.form.get("otp", "")
        if not re.fullmatch(r"\d{6}", code): flash("Enter any 6-digit OTP.", "error"); return render_template("otp.html")
        if session.get("transfer_draft"): return redirect(url_for("transfer_execute"))
        customer = fetch_one("SELECT * FROM customers WHERE customer_id=%s", (session.get("pending_customer_id"),))
        if not customer: return redirect(url_for("login"))
        connection = get_connection(); cursor = connection.cursor(); cursor.execute("INSERT INTO login_history(customer_id,ip_address,device_id,status) VALUES(%s,%s,%s,'Success')", (customer["customer_id"], request.remote_addr, session.get("pending_device_id"))); connection.commit(); cursor.close(); connection.close()
        session["customer_id"] = customer["customer_id"]; session["customer_name"] = customer["customer_name"]; session["login_id"] = session.pop("pending_login_id", "Account Holder User"); session["device_id"] = session.pop("pending_device_id"); session.pop("pending_customer_id", None); session.permanent = True
        return redirect(url_for("dashboard"))
    return render_template("otp.html", purpose=request.args.get("purpose", "transfer"))

@app.route("/logout")
def logout(): session.clear(); flash("You have been logged out.", "success"); return redirect(url_for("login"))

@app.route("/dashboard")
@login_required
def dashboard():
    accounts = account_rows(); ids = tuple(a["account_id"] for a in accounts) or (0,)
    placeholders = ",".join(["%s"] * len(ids))
    recent = fetch_all(f"SELECT * FROM v_account_transaction_ledger WHERE account_id IN ({placeholders}) ORDER BY transaction_time DESC LIMIT 5", ids)
    alerts = fetch_all("SELECT * FROM v_customer_alerts WHERE customer_id=%s AND alert_status IN ('New','Under Review') ORDER BY created_at DESC", (session["customer_id"],))
    last = fetch_one("SELECT login_time FROM login_history WHERE customer_id=%s AND status='Success' ORDER BY login_id DESC LIMIT 1,1", (session["customer_id"],))
    return render_template("dashboard.html", customer=current_customer(), accounts=accounts, recent=recent, alerts=alerts, last_login=last)

@app.route("/accounts/<int:account_id>")
@login_required
def account_summary(account_id):
    account = fetch_one("SELECT * FROM v_account_summary WHERE account_id=%s AND customer_id=%s", (account_id, session["customer_id"]))
    if not account: flash("Account not found.", "error"); return redirect(url_for("dashboard"))
    return render_template("account.html", account=account)

def statement_rows(account_id):
    account = fetch_one("SELECT * FROM accounts WHERE account_id=%s AND customer_id=%s", (account_id, session["customer_id"]))
    if not account: return None, []
    sql = "SELECT * FROM v_account_transaction_ledger WHERE account_id=%s"; values = [account_id]
    direction = request.args.get("direction", ""); kind = request.args.get("type", "")
    if direction == "debit": sql += " AND debit_amount > 0"
    if direction == "credit": sql += " AND credit_amount > 0"
    if kind: sql += " AND transaction_type=%s"; values.append(kind)
    sql += " ORDER BY transaction_time DESC LIMIT 10"; rows = fetch_all(sql, tuple(values)); running = Decimal(account["balance"])
    for row in rows:
        row["running_balance"] = running
        running += Decimal(row["debit_amount"] or 0) - Decimal(row["credit_amount"] or 0)
    return account, rows

@app.route("/statement/<int:account_id>")
@login_required
def statement(account_id):
    account, rows = statement_rows(account_id)
    if not account: return redirect(url_for("dashboard"))
    return render_template("statement.html", account=account, rows=rows)

@app.route("/statement/<int:account_id>/csv")
@login_required
def statement_csv(account_id):
    account, rows = statement_rows(account_id)
    if not account: return redirect(url_for("dashboard"))
    output = io.StringIO(); writer = csv.writer(output); writer.writerow(["Date", "Type", "Debit", "Credit", "Status"])
    for row in rows: writer.writerow([row["transaction_time"], row["transaction_type"], row["debit_amount"], row["credit_amount"], row["status"]])
    return Response(output.getvalue(), mimetype="text/csv", headers={"Content-Disposition": f"attachment; filename=statement_{account_id}.csv"})

@app.route("/transfer", methods=["GET", "POST"])
@login_required
def transfer():
    accounts = account_rows(); beneficiaries = fetch_all("SELECT * FROM beneficiaries WHERE customer_id=%s AND status='Active' ORDER BY added_date DESC", (session["customer_id"],)); modes = fetch_all("SELECT * FROM transfer_modes WHERE active=1")
    if request.method == "POST":
        data = request.form.to_dict(); mode = data.get("mode"); amount = Decimal(data.get("amount") or 0)
        if mode not in {m["mode_code"] for m in modes}: flash("Choose a transfer mode.", "error")
        elif amount <= 0: flash("Enter a valid positive amount.", "error")
        elif data.get("receiver_kind") == "direct" and amount > 50000: flash("Direct transfers are limited to ₹50,000 per day.", "error")
        elif data.get("receiver_kind") == "direct" and data.get("account_number") != data.get("confirm_account_number"): flash("Receiver account numbers do not match.", "error")
        else:
            if data.get("receiver_kind") == "saved":
                ben = fetch_one("SELECT * FROM beneficiaries WHERE beneficiary_id=%s AND customer_id=%s", (data.get("beneficiary_id"), session["customer_id"])); data.update({"receiver_number": ben["beneficiary_account"], "receiver_ifsc": ben.get("ifsc") or "FINW0000001", "receiver_name": ben.get("beneficiary_name") or "Beneficiary"})
            data["amount"] = str(amount); session["transfer_draft"] = data; return render_template("transfer_review.html", draft=data)
    return render_template("transfer.html", accounts=accounts, beneficiaries=beneficiaries, modes=modes)

@app.route("/transfer/execute", methods=["GET", "POST"])
@login_required
def transfer_execute():
    draft = session.pop("transfer_draft", None)
    if not draft: return redirect(url_for("transfer"))
    receiver = fetch_one("SELECT account_id FROM accounts WHERE account_number=%s", (draft.get("receiver_number"),))
    try:
        connection = get_connection(); cursor = connection.cursor()
        cursor.execute("CALL transfer_money(%s,%s,%s,%s,%s,%s,%s,%s,%s,NOW(),%s,%s,@tid,@ref,@msg)", (draft["sender_account_id"], receiver["account_id"] if receiver else None, draft.get("receiver_number"), draft.get("receiver_name"), draft.get("receiver_ifsc"), draft.get("upi_id"), draft["amount"], draft["mode"], session["device_id"], current_customer()["city"], draft.get("remarks")))
        while cursor.nextset(): pass
        cursor.execute("SELECT @tid AS transaction_id,@ref AS reference_no,@msg AS message"); result = cursor.fetchone(); connection.commit(); cursor.close(); connection.close()
        if draft.get("save_beneficiary") == "on" and draft.get("receiver_kind") == "direct":
            connection = get_connection(); cursor = connection.cursor(); cursor.execute("CALL add_beneficiary(%s,%s,%s,%s,%s,%s)", (session["customer_id"], draft.get("receiver_name"), draft.get("receiver_name"), draft.get("receiver_number"), draft.get("receiver_ifsc"), "External Bank")); connection.commit(); cursor.close(); connection.close()
        txn = fetch_one("SELECT * FROM `transactions` WHERE transaction_id=%s", (result[0],)); return render_template("transfer_result.html", result={"id":result[0],"reference":result[1],"message":result[2]}, txn=txn)
    except mysql.connector.Error as error:
        flash("Transfer could not be completed: " + error.msg, "error"); return redirect(url_for("transfer"))

@app.route("/beneficiaries", methods=["GET", "POST"])
@login_required
def beneficiaries():
    if request.method == "POST":
        form = request.form
        if form.get("account_number") != form.get("confirm_account_number"): flash("Account numbers do not match.", "error")
        else:
            try:
                connection=get_connection(); cursor=connection.cursor(); cursor.execute("CALL add_beneficiary(%s,%s,%s,%s,%s,%s)", (session["customer_id"],form["name"],form["nickname"],form["account_number"],form["ifsc"].upper(),form["bank_name"])); connection.commit(); cursor.close(); connection.close(); flash("Beneficiary added. New beneficiary limit: ₹25,000 for 24 hours.", "success")
            except mysql.connector.Error as error: flash(error.msg, "error")
    rows=fetch_all("SELECT * FROM beneficiaries WHERE customer_id=%s ORDER BY added_date DESC", (session["customer_id"],)); return render_template("beneficiaries.html", beneficiaries=rows)

@app.post("/beneficiaries/<int:beneficiary_id>/remove")
@login_required
def beneficiary_remove(beneficiary_id):
    connection=get_connection(); cursor=connection.cursor(); cursor.execute("UPDATE beneficiaries SET status='Removed' WHERE beneficiary_id=%s AND customer_id=%s", (beneficiary_id,session["customer_id"])); connection.commit(); cursor.close(); connection.close(); flash("Beneficiary removed.", "success"); return redirect(url_for("beneficiaries"))

@app.route("/alerts")
@login_required
def alerts(): return render_template("alerts.html", alerts=fetch_all("SELECT * FROM v_customer_alerts WHERE customer_id=%s ORDER BY created_at DESC", (session["customer_id"],)))

# Show the customer UPI ID and QR code used for receiving DB Bank payments.
@app.route("/my-upi")
@login_required
def my_upi():
    upi = fetch_one("SELECT upi_id, status FROM customer_upi_ids WHERE customer_id=%s", (session["customer_id"],))
    account = fetch_one("SELECT account_number FROM accounts WHERE customer_id=%s ORDER BY account_id LIMIT 1", (session["customer_id"],))
    if not upi:
        flash("Your UPI ID is not available. Run SQL migration 19.", "error")
        return redirect(url_for("dashboard"))
    return render_template("my_upi.html", customer=current_customer(), upi=upi,
        account=account, qr_file=f"CUST{session['customer_id']:03d}.png")

@app.route("/profile", methods=["GET","POST"])
@login_required
def profile():
    if request.method == "POST":
        connection=get_connection(); cursor=connection.cursor(); cursor.execute("UPDATE devices SET status=%s WHERE device_id=%s AND customer_id=%s", (request.form["status"],request.form["device_id"],session["customer_id"])); connection.commit(); cursor.close(); connection.close(); flash("Device status updated.", "success")
    return render_template("profile.html", customer=current_customer(), devices=fetch_all("SELECT * FROM devices WHERE customer_id=%s",(session["customer_id"],)), logins=fetch_all("SELECT * FROM login_history WHERE customer_id=%s ORDER BY login_time DESC LIMIT 10",(session["customer_id"],)))

@app.route("/analyst/login", methods=["GET", "POST"])
def analyst_login():
    if request.method == "POST":
        analyst_name = request.form.get("username", "").strip() or "Bank Analyst"
        session.clear()
        session["analyst_name"] = analyst_name
        session["analyst_last_activity"] = datetime.utcnow().isoformat()
        session.permanent = True
        return redirect(url_for("analyst"))
    return render_template("analyst_login.html")

@app.route("/analyst/logout")
def analyst_logout():
    session.clear()
    return redirect(url_for("analyst_login"))

# Display open fraud work, customers, rules, and completed analyst actions.
@app.route("/analyst", methods=["GET", "POST"])
@analyst_required
def analyst():
    if request.method == "POST":
        action = request.form.get("action")

        # Generate varied SQL-only suspicious transactions for the presentation.
        if action == "load_demo":
            connection = get_connection(); cursor = connection.cursor()
            try:
                cursor.execute("CALL load_analyst_demo_alerts()")
                while cursor.nextset(): pass
                connection.commit()
                flash("Nine suspicious demo transactions were added to the fraud queue.", "success")
            except mysql.connector.Error as error:
                connection.rollback()
                flash("Demo transactions could not be added: " + error.msg, "error")
            finally:
                cursor.close(); connection.close()
            return redirect(url_for("analyst"))

        transaction_id = request.form.get("transaction_id")
        notes = request.form.get("notes", "")[:250]
        if not transaction_id:
            flash("Transaction was not supplied.", "error")
            return redirect(url_for("analyst"))
        connection = get_connection(); cursor = connection.cursor()
        try:
            if action == "approve":
                cursor.execute("CALL approve_held_transaction(%s)", (transaction_id,))
                action_name = "Approved"
            elif action == "reject":
                cursor.execute("CALL reject_held_transaction(%s)", (transaction_id,))
                action_name = "Rejected"
            elif action == "false":
                cursor.execute("UPDATE fraud_alerts SET alert_status='False Positive' WHERE transaction_id=%s", (transaction_id,))
                action_name = "False Positive"
            else:
                cursor.execute("UPDATE fraud_alerts SET alert_status='Reviewed' WHERE transaction_id=%s", (transaction_id,))
                action_name = "Reviewed"
            cursor.execute("""INSERT INTO analyst_action_logs(transaction_id, analyst_name, action_name, notes)
                VALUES(%s,%s,%s,%s)""", (transaction_id, session["analyst_name"], action_name, notes))
            connection.commit()
            flash("Analyst action completed: " + action_name + ".", "success")
        except mysql.connector.Error as error:
            connection.rollback()
            flash("Action could not be completed: " + error.msg, "error")
        finally:
            cursor.close(); connection.close()
        return redirect(url_for("analyst"))

    alerts = fetch_all("""SELECT a.*, t.status AS transaction_status, t.reference_no, t.receiver_name,
        t.receiver_account_number, sender.account_number AS sender_account, c.customer_name, c.city
        FROM v_open_alerts AS a
        INNER JOIN transactions AS t ON t.transaction_id=a.transaction_id
        INNER JOIN accounts AS sender ON sender.account_id=t.sender_account_id
        INNER JOIN customers AS c ON c.customer_id=sender.customer_id
        ORDER BY a.risk_score DESC, a.created_at DESC""")
    counts = fetch_one("""SELECT
        (SELECT COUNT(*) FROM fraud_alerts WHERE DATE(created_at)=CURDATE()) AS today_alerts,
        (SELECT COUNT(*) FROM fraud_alerts WHERE severity='High' AND alert_status IN ('New','Under Review')) AS high_risk,
        (SELECT COUNT(*) FROM transactions WHERE status='Pending') AS held_transactions,
        (SELECT COUNT(*) FROM fraud_alerts WHERE alert_status IN ('New','Under Review')) AS open_alerts""")

    # Show risk results for all recent website, Android UPI, and presentation transactions.
    recent_transactions = fetch_all("""SELECT t.transaction_id, t.reference_no, t.transaction_time,
        t.amount, t.transaction_type, t.status, sender.account_number AS sender_account,
        c.customer_name, COALESCE(l.risk_score, 0) AS risk_score,
        COALESCE(l.severity, 'Not analysed') AS severity,
        CASE WHEN t.remarks LIKE 'ANALYST DEMO:%' THEN 'Demo scenario' ELSE 'Customer transaction' END AS source,
        COALESCE(MAX(a.detection_reason), GROUP_CONCAT(DISTINCT r.rule_name ORDER BY r.rule_name SEPARATOR '; '),
            'No active fraud rule matched') AS detection_reason
        FROM transactions AS t
        INNER JOIN accounts AS sender ON sender.account_id = t.sender_account_id
        INNER JOIN customers AS c ON c.customer_id = sender.customer_id
        LEFT JOIN transaction_analysis_logs AS l ON l.transaction_id = t.transaction_id
        LEFT JOIN fraud_alerts AS a ON a.transaction_id = t.transaction_id
        LEFT JOIN transaction_rule_hits AS h ON h.transaction_id = t.transaction_id
        LEFT JOIN detection_rules AS r ON r.rule_id = h.rule_id
        GROUP BY t.transaction_id, t.reference_no, t.transaction_time, t.amount, t.transaction_type,
            t.status, sender.account_number, c.customer_name, l.risk_score, l.severity, t.remarks
        ORDER BY t.transaction_time DESC, t.transaction_id DESC LIMIT 20""")
    return render_template("analyst.html", analyst_name=session["analyst_name"], alerts=alerts, counts=counts,
        rules=fetch_all("SELECT * FROM v_rule_effectiveness ORDER BY times_fired DESC, rule_name LIMIT 5"),
        customers=fetch_all("SELECT * FROM v_high_risk_customers ORDER BY total_fraud_score DESC, customer_name LIMIT 10"),
        daily=fetch_all("SELECT * FROM v_daily_alert_summary ORDER BY alert_date DESC LIMIT 7"),
        actions=fetch_all("SELECT * FROM v_recent_analyst_actions ORDER BY action_time DESC LIMIT 8"),
        recent_transactions=recent_transactions)

@app.route("/demo")
@login_required
def demo(): return render_template("demo.html")

# Authenticate one of the supplied demo customers for the Android UPI application.
@app.post("/api/mobile/login")
def mobile_login():
    data = request.get_json(silent=True) or {}
    login_id = str(data.get("login_id", "")).strip()
    password = str(data.get("password", ""))
    customer = fetch_one("""SELECT c.customer_id, c.customer_name, c.city
        FROM website_users AS u INNER JOIN customers AS c ON c.customer_id = u.customer_id
        WHERE u.login_id=%s AND u.password_hash=SHA2(%s,256) AND u.status='Active'""", (login_id, password))
    if not customer:
        return mobile_error("Invalid Customer ID or password.", 401)
    connection = get_connection(); cursor = connection.cursor()
    try:
        device_name = "DB Bank UPI Android"
        cursor.execute("SELECT device_id FROM devices WHERE customer_id=%s AND device_name=%s", (customer["customer_id"], device_name))
        row = cursor.fetchone()
        if row:
            device_id = row[0]
            cursor.execute("UPDATE devices SET status='Active' WHERE device_id=%s", (device_id,))
        else:
            cursor.execute("""INSERT INTO devices(customer_id,device_name,device_type,registration_date,status)
                VALUES(%s,%s,'Mobile',NOW(),'Active')""", (customer["customer_id"], device_name))
            device_id = cursor.lastrowid
        token = secrets.token_urlsafe(32)
        cursor.execute("""INSERT INTO mobile_sessions(session_token,customer_id,device_id,expires_at,status)
            VALUES(%s,%s,%s,DATE_ADD(NOW(), INTERVAL 8 HOUR),'Active')""", (token, customer["customer_id"], device_id))
        cursor.execute("""INSERT INTO login_history(customer_id,ip_address,device_id,status)
            VALUES(%s,%s,%s,'Success')""", (customer["customer_id"], request.remote_addr, device_id))
        connection.commit()
    finally:
        cursor.close(); connection.close()
    return jsonify({"success": True, "token": token, "customer": customer})

# Return accounts and the shared beneficiary list for the authenticated mobile user.
@app.get("/api/mobile/home")
def mobile_home():
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    accounts = fetch_all("SELECT * FROM v_account_summary WHERE customer_id=%s ORDER BY account_id", (mobile["customer_id"],))
    beneficiaries = fetch_all("""SELECT beneficiary_id, beneficiary_name, nickname, beneficiary_account, ifsc, bank_name
        FROM beneficiaries WHERE customer_id=%s AND status='Active' ORDER BY beneficiary_name""", (mobile["customer_id"],))
    upi = fetch_one("SELECT upi_id FROM customer_upi_ids WHERE customer_id=%s AND status='Active'", (mobile["customer_id"],))
    return jsonify({"success": True, "customer": {"customer_id": mobile["customer_id"], "name": mobile["customer_name"],
        "upi_id": upi["upi_id"] if upi else ""}, "accounts": accounts, "beneficiaries": beneficiaries})

# Show the latest debit and credit entries for one account owned by the mobile user.
@app.get("/api/mobile/accounts/<int:account_id>/transactions")
def mobile_transactions(account_id):
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    account = fetch_one("SELECT account_id FROM accounts WHERE account_id=%s AND customer_id=%s", (account_id, mobile["customer_id"]))
    if not account: return mobile_error("Account not found.", 404)
    rows = fetch_all("""SELECT transaction_time, transaction_type, reference_no, debit_amount, credit_amount, status
        FROM v_account_transaction_ledger WHERE account_id=%s ORDER BY transaction_time DESC LIMIT 10""", (account_id,))
    return jsonify({"success": True, "transactions": rows})

# Send a UPI payment through the same MySQL transfer_money procedure used by the website.
@app.post("/api/mobile/upi/pay")
def mobile_upi_pay():
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    data = request.get_json(silent=True) or {}
    try:
        sender_id = int(data.get("sender_account_id")); amount = Decimal(str(data.get("amount", "0")))
    except (TypeError, ValueError):
        return mobile_error("Enter a valid account and amount.")
    sender = fetch_one("SELECT account_id FROM accounts WHERE account_id=%s AND customer_id=%s", (sender_id, mobile["customer_id"]))
    if not sender or amount <= 0: return mobile_error("Choose your account and enter a positive amount.")
    beneficiary = None
    if data.get("beneficiary_id"):
        beneficiary = fetch_one("""SELECT * FROM beneficiaries WHERE beneficiary_id=%s AND customer_id=%s AND status='Active'""", (data["beneficiary_id"], mobile["customer_id"]))
        if not beneficiary: return mobile_error("Saved beneficiary was not found.")
    receiver_number = beneficiary["beneficiary_account"] if beneficiary else str(data.get("receiver_account_number", "")).strip()
    receiver_name = beneficiary.get("beneficiary_name") if beneficiary else str(data.get("receiver_name", "")).strip()
    # A QR-only UPI payment has no bank account number; store its UPI ID as the external receiver reference.
    upi_id = str(data.get("upi_id", "")).strip()
    if not receiver_number and upi_id:
        receiver_number = upi_id
    if not receiver_number or not receiver_name: return mobile_error("Choose a beneficiary or enter receiver details.")
    receiver = fetch_one("SELECT account_id FROM accounts WHERE account_number=%s", (receiver_number,))
    if receiver and receiver["account_id"] == sender_id: return mobile_error("You cannot pay the same account.")
    if not beneficiary and amount > Decimal("50000"): return mobile_error("Direct UPI payments are limited to ₹50,000.")
    connection = get_connection(); cursor = connection.cursor()
    try:
        cursor.execute("CALL transfer_money(%s,%s,%s,%s,%s,%s,%s,'UPI',%s,NOW(),%s,%s,@tid,@ref,@msg)",
            (sender_id, receiver["account_id"] if receiver else None, receiver_number, receiver_name,
             "FINW0000001" if receiver else None, upi_id, amount, mobile["device_id"], mobile["city"], str(data.get("remarks", "UPI payment"))[:200]))
        while cursor.nextset(): pass
        cursor.execute("SELECT @tid AS transaction_id,@ref AS reference_no,@msg AS message")
        result = cursor.fetchone(); connection.commit()
    except mysql.connector.Error as error:
        connection.rollback(); return mobile_error(error.msg)
    finally:
        cursor.close(); connection.close()
    return jsonify({"success": True, "transaction_id": result[0], "reference_no": result[1], "message": result[2]})

# Return customer details, known devices, and fraud alerts for the mobile Profile & Security screen.
@app.get("/api/mobile/profile")
def mobile_profile():
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    customer = fetch_one("SELECT customer_name, email, phone, city FROM customers WHERE customer_id=%s", (mobile["customer_id"],))
    devices = fetch_all("SELECT device_name, device_type, registration_date, status FROM devices WHERE customer_id=%s ORDER BY registration_date DESC", (mobile["customer_id"],))
    alerts = fetch_all("SELECT risk_score, severity, detection_reason, alert_status, created_at FROM v_customer_alerts WHERE customer_id=%s ORDER BY created_at DESC LIMIT 10", (mobile["customer_id"],))
    return jsonify({"success": True, "customer": customer, "devices": devices, "alerts": alerts})

# Return fraud and money-request notifications for the Android notification centre.
@app.get("/api/mobile/notifications")
def mobile_notifications():
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    alerts = fetch_all("SELECT severity, detection_reason, alert_status, created_at FROM v_customer_alerts WHERE customer_id=%s AND alert_status IN ('New','Under Review') ORDER BY created_at DESC", (mobile["customer_id"],))
    requests = fetch_all("""SELECT r.request_id, c.customer_name, r.amount, r.remarks, r.created_at
        FROM upi_payment_requests AS r INNER JOIN customers AS c ON c.customer_id=r.requester_customer_id
        WHERE r.receiver_customer_id=%s AND r.request_status='New' ORDER BY r.created_at DESC""", (mobile["customer_id"],))
    return jsonify({"success": True, "fraud_alerts": alerts, "payment_requests": requests})

# Create a request for money from one of the customer's saved DB Bank beneficiaries.
@app.post("/api/mobile/request-money")
def mobile_request_money():
    mobile = mobile_session()
    if not mobile: return mobile_error("Please sign in again.", 401)
    data = request.get_json(silent=True) or {}
    try:
        beneficiary_id = int(data.get("beneficiary_id")); amount = Decimal(str(data.get("amount", "0")))
    except (TypeError, ValueError):
        return mobile_error("Choose a contact and enter a valid amount.")
    beneficiary = fetch_one("SELECT beneficiary_account FROM beneficiaries WHERE beneficiary_id=%s AND customer_id=%s AND status='Active'", (beneficiary_id, mobile["customer_id"]))
    if not beneficiary or amount <= 0: return mobile_error("Choose a contact and enter a positive amount.")
    receiver = fetch_one("SELECT customer_id FROM accounts WHERE account_number=%s", (beneficiary["beneficiary_account"],))
    if not receiver: return mobile_error("Money requests are available for DB Bank customers only.")
    connection = get_connection(); cursor = connection.cursor()
    try:
        cursor.execute("""INSERT INTO upi_payment_requests(requester_customer_id,receiver_customer_id,amount,remarks)
            VALUES(%s,%s,%s,%s)""", (mobile["customer_id"], receiver["customer_id"], amount, str(data.get("remarks", ""))[:200]))
        request_id = cursor.lastrowid; connection.commit()
    finally:
        cursor.close(); connection.close()
    return jsonify({"success": True, "request_id": request_id, "message": "Money request sent successfully."})

# End a mobile session so its bearer token cannot be used again.
@app.post("/api/mobile/logout")
def mobile_logout():
    token = request.headers.get("Authorization", "").removeprefix("Bearer ").strip()
    if token:
        connection = get_connection(); cursor = connection.cursor()
        try:
            cursor.execute("UPDATE mobile_sessions SET status='Logged Out' WHERE session_token=%s", (token,)); connection.commit()
        finally:
            cursor.close(); connection.close()
    return jsonify({"success": True})

# Hide database implementation details and show a safe message to portal users.
@app.errorhandler(mysql.connector.Error)
def database_error(error):
    app.logger.error("Database request failed: %s", error)
    flash("The banking service is temporarily unavailable. Please try again.", "error")
    return redirect(url_for("login") if "customer_id" not in session else url_for("dashboard"))

# Hide unexpected implementation errors from browser users during the academic demo.
@app.errorhandler(500)
def unexpected_error(error):
    app.logger.exception("Unexpected portal error: %s", error)
    flash("Something went wrong. Please try again.", "error")
    return redirect(url_for("login") if "customer_id" not in session else url_for("dashboard"))

if __name__ == "__main__": app.run(host=APP_HOST, port=5000, debug=False)
