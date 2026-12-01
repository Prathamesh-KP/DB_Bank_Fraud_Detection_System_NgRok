# FinWatch Framework – Net Banking Desktop App

This Tkinter application is the customer-facing Net Banking interface. It communicates only with the local Flask API and never stores a MySQL password.

## Features

- Demo customer selector
- Account balance overview
- Credit/debit transaction ledger
- Beneficiary and device list
- Net Banking transfer form
- MySQL-generated fraud score and severity result after a transfer

## Run the application

1. Start the Flask API in the `finwatch/api` folder and keep it running.
2. Open a second PowerShell window.
3. Run:

```powershell
cd "X:\Second Year BTech Computer Science\Semester 3\DBMS\Course Project\New folder\finwatch\apps\netbanking"
python netbanking_app.py
```

## Demo steps

1. Select a customer, for example Rahul Sharma.
2. Open **Account Overview** and **Credit / Debit Ledger**.
3. Open **Transfer Money**.
4. Select a sender account, beneficiary, and registered device.
5. Enter a small amount and send the transfer.
6. The confirmation dialog displays the transaction ID, SQL-generated risk score, and severity.
