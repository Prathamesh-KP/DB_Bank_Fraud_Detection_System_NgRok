# DB Bank – Net Banking and UPI Framework

DB Bank is a Flask, MySQL 8, and native Android UPI demonstration project for a DBMS course. It uses simple parameterized SQL, MySQL constraints, triggers, views, and stored procedures. Fraud scoring remains in the existing SQL `analyze_transaction` procedure.

## Fresh setup

1. Run SQL scripts `01` to `12` in MySQL Workbench.
2. Run SQL migrations 13 through 20 in numeric order, after scripts 01 to 12.
3. Copy `.env.example` to `.env` and enter the local MySQL password and a secret key.
4. Install Python packages and start the browser portal:

```powershell
cd "X:\Second Year BTech Computer Science\Semester 3\DBMS\Course Project\DBMS Project_0\finwatch"
python -m pip install -r requirements.txt
python app.py
```

5. Open `http://127.0.0.1:5000`.

## Presentation startup with ngrok (two Command Prompt windows)

Use this setup when the website and Android phone need to work from different Wi-Fi networks or mobile data. Keep both windows open throughout the presentation.

### Command Prompt 1 — start Flask and MySQL-backed application

```powershell
cd "X:\Second Year BTech Computer Science\Semester 3\DBMS\Course Project\DBMS Project_0\finwatch"
python app.py
```

### Command Prompt 2 — publish Flask through the public ngrok HTTPS address

```powershell
ngrok http 5000
```

The configured ngrok development address is:

- Net Banking portal: `https://expend-resupply-zigzagged.ngrok-free.dev/login`
- Analyst Dashboard: `https://expend-resupply-zigzagged.ngrok-free.dev/analyst/login`

Open the Net Banking URL in any browser. For the analyst portal, any analyst username and password work in this academic demonstration.

The Android UPI application uses the same public ngrok API address. Install the current debug APK on the phone:

```text
android_upi\app\build\outputs\apk\debug\app-debug.apk
```

If the ngrok development address changes in the future, update `API_BASE_URL` in `android_upi/app/build.gradle`, rebuild the APK, and reinstall it. The Flask and ngrok processes must remain running for the website and Android app to work.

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
3. Run it on an Android Emulator or install the debug APK on a physical phone.
4. The current Android build uses the public ngrok `API_BASE_URL`, so it can communicate with the same Flask/MySQL application from any Wi-Fi network while Flask and ngrok remain running.

The Android app uses `/api/mobile/*`; it never connects directly to MySQL and never contains a MySQL password. Its UPI payment endpoint calls the same `transfer_money` procedure as the website.

## Bank analyst dashboard (Phase 10)

Open http://127.0.0.1:5000/analyst/login locally, or `https://expend-resupply-zigzagged.ngrok-free.dev/analyst/login` during the public ngrok demonstration. Any analyst ID and password work for this academic demonstration. The analyst dashboard shows open alerts, high-risk customers, daily alert totals, rule effectiveness, held transactions, and a decision audit log. It uses existing MySQL procedures to approve or reject held payments. Select **Load 9 suspicious demo transactions** to generate varied SQL-only alerts between the existing demo customers.

## Main database safety demonstration

`transfer_money` starts a MySQL transaction, locks the sender row with `SELECT ... FOR UPDATE`, checks balance and transfer limits, inserts the transaction, calls `analyze_transaction`, then commits. An error invokes its rollback handler. High-risk transfers are changed to Pending and held until an analyst approves or rejects them.

## Legacy UI

`apps/netbanking` is the archived Tkinter prototype. The browser portal in this folder is the main customer interface.
