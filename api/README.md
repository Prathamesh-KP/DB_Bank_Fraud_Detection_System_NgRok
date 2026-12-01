# FinWatch API

This Flask API is the bridge between the user applications and `finwatch_db`. It does not calculate fraud scores. It calls MySQL procedures and reads MySQL views; therefore, fraud detection remains SQL-only.

## Setup

1. Run SQL scripts `01` through `11` in MySQL Workbench.
2. Open PowerShell in this `api` folder.
3. Create and activate a virtual environment:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
```

4. Install dependencies:

```powershell
pip install -r requirements.txt
```

5. Set the MySQL password for the current PowerShell window:

```powershell
$env:FINWATCH_DB_PASSWORD = "your_mysql_password"
```

6. Start the API:

```powershell
python app.py
```

The API runs at `http://127.0.0.1:5000`.

## First test

Open this URL in a browser after starting the API:

```text
http://127.0.0.1:5000/api/health
```

Expected result: JSON showing `success: true`, the `finwatch_db` name, and a server time.

## Important endpoints

| Method | Endpoint | Use |
|---|---|---|
| GET | `/api/customers/1/accounts` | Customer account balances. |
| GET | `/api/accounts/1/ledger` | Credit/debit ledger. |
| GET | `/api/customers/1/beneficiaries` | Saved beneficiaries. |
| GET | `/api/customers/1/devices` | Registered devices. |
| POST | `/api/netbanking/transfers` | Net Banking payment. |
| POST | `/api/upi/payments` | UPI payment. |
| GET | `/api/admin/open-alerts` | New and under-review fraud alerts. |
| GET | `/api/admin/high-risk-customers` | Customer fraud scores. |
| GET | `/api/admin/rule-effectiveness` | Rule-firing counts. |
| PATCH | `/api/admin/alerts/{alert_id}` | Update fraud alert review status. |

## Example UPI payment body

```json
{
  "customer_id": 1,
  "sender_account_id": 1,
  "receiver_account_id": 3,
  "amount": 1500.00,
  "transaction_time": "2026-11-30 10:30:00",
  "location": "Mumbai",
  "device_id": 1
}
```
