# DB Bank – Net Banking and UPI Framework

DB Bank is a Flask, MySQL 8, and native Android UPI demonstration project for a DBMS course. It uses simple parameterized SQL, MySQL constraints, triggers, views, and stored procedures. Fraud scoring remains in the existing SQL `analyze_transaction` procedure.

## Fresh setup

1. Run SQL scripts `01` to `12` in MySQL Workbench.
2. Run SQL migrations 13 through 19 in numeric order, after scripts 01 to 12.
3. Copy `.env.example` to `.env` and enter the local MySQL password and a secret key.
4. Install Python packages and start the browser portal:

```powershell
cd "X:\Second Year BTech Computer Science\Semester 3\DBMS\Course Project\DBMS Project_0\finwatch"
python -m pip install -r requirements.txt
python app.py
```

5. Open `http://127.0.0.1:5000`.

## Demo customer logins

Use the following accounts in both the website and the Android UPI application. The website accepts any six-digit OTP; the Android application accepts any six-digit demo UPI PIN.

| Customer ID | Password | Customer |
|---|---|---|
| CUST001 | Maze@001 | Rahul Sharma |
| CUST002 | Maze@002 | Priya Deshmukh |
| CUST003 | Maze@003 | Amit Patel |
| CUST004 | Maze@004 | Sneha Reddy |
| CUST005 | Maze@005 | Vikram Singh |
| CUST006 | Maze@006 | Ananya Iyer |
| CUST007 | Maze@007 | Rohan Kulkarni |
| CUST008 | Maze@008 | Kavya Nair |
| CUST009 | Maze@009 | Arjun Mehta |
| CUST010 | Maze@010 | Neha Verma |

Every customer has the other nine primary accounts preloaded as saved beneficiaries. An internal payment credits the recipient account via the existing MySQL trigger.

## Android UPI application (Phase 9)

1. Start the Flask application above and keep it running.
2. Open [android_upi](./android_upi) in Android Studio and allow Gradle sync.
3. Run it on an Android Emulator. `10.0.2.2:5000` is already configured as the emulator address for the local Flask server.
4. For a physical phone, replace `API_BASE_URL` in `android_upi/app/build.gradle` with `http://YOUR_COMPUTER_LAN_IP:5000`, then start Flask with a LAN-accessible host only for the local demonstration.

The Android app uses `/api/mobile/*`; it never connects directly to MySQL and never contains a MySQL password. Its UPI payment endpoint calls the same `transfer_money` procedure as the website.

## Bank analyst dashboard (Phase 10)

Open http://127.0.0.1:5000/analyst/login. Any analyst ID and password work for this academic demonstration. The analyst dashboard shows open alerts, high-risk customers, daily alert totals, rule effectiveness, held transactions, and a decision audit log. It uses existing MySQL procedures to approve or reject held payments.

## Main database safety demonstration

`transfer_money` starts a MySQL transaction, locks the sender row with `SELECT ... FOR UPDATE`, checks balance and transfer limits, inserts the transaction, calls `analyze_transaction`, then commits. An error invokes its rollback handler. High-risk transfers are changed to Pending and held until an analyst approves or rejects them.

## Legacy UI

`apps/netbanking` is the archived Tkinter prototype. The browser portal in this folder is the main customer interface.
