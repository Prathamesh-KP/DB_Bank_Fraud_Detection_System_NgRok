"""FinWatch Framework Net Banking desktop application.

Start the Flask API before opening this Tkinter application.
"""

import json
import os
from datetime import datetime
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
import tkinter as tk
from tkinter import messagebox, ttk


# Read the local Flask API address from an environment variable when available.
API_BASE_URL = os.getenv("FINWATCH_API_URL", "http://127.0.0.1:5000/api")


# Send a JSON request to the Flask API and return its JSON response.
def api_request(path, method="GET", body=None):
    request_data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        request_data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"

    request = Request(API_BASE_URL + path, data=request_data, headers=headers, method=method)
    try:
        with urlopen(request, timeout=10) as response:
            response_data = json.loads(response.read().decode("utf-8"))
            if not response_data.get("success", True):
                raise RuntimeError(response_data.get("message", "API request failed"))
            return response_data
    except HTTPError as error:
        response_text = error.read().decode("utf-8")
        try:
            return json.loads(response_text)
        except json.JSONDecodeError:
            raise RuntimeError("API request failed: " + response_text) from error
    except URLError as error:
        raise RuntimeError("Cannot reach the FinWatch API. Start app.py first.\n" + str(error.reason)) from error


# Create the customer-facing Net Banking desktop interface.
class NetBankingApp(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("FinWatch Framework - Net Banking")
        self.geometry("1120x700")
        self.minsize(960, 600)

        self.customers = {}
        self.accounts = {}
        self.beneficiaries = {}
        self.devices = {}

        self.customer_var = tk.StringVar()
        self.ledger_account_var = tk.StringVar()
        self.sender_var = tk.StringVar()
        self.beneficiary_var = tk.StringVar()
        self.device_var = tk.StringVar()
        self.amount_var = tk.StringVar()
        self.location_var = tk.StringVar()
        self.status_var = tk.StringVar(value="Connect to the API and choose a customer.")

        self.create_widgets()
        self.load_customers()

    # Build the header and notebook tabs.
    def create_widgets(self):
        header = ttk.Frame(self, padding=12)
        header.pack(fill="x")
        ttk.Label(header, text="FinWatch Framework", font=("Segoe UI", 20, "bold")).pack(side="left")
        ttk.Label(header, text="Net Banking", font=("Segoe UI", 12)).pack(side="left", padx=12)

        selector = ttk.Frame(self, padding=(12, 0, 12, 8))
        selector.pack(fill="x")
        ttk.Label(selector, text="Demo customer:").pack(side="left")
        self.customer_combo = ttk.Combobox(selector, textvariable=self.customer_var, state="readonly", width=35)
        self.customer_combo.pack(side="left", padx=8)
        self.customer_combo.bind("<<ComboboxSelected>>", lambda event: self.refresh_customer_data())
        ttk.Button(selector, text="Refresh", command=self.refresh_customer_data).pack(side="left")

        self.notebook = ttk.Notebook(self)
        self.notebook.pack(fill="both", expand=True, padx=12, pady=4)
        self.create_accounts_tab()
        self.create_ledger_tab()
        self.create_transfer_tab()
        self.create_beneficiaries_tab()

        ttk.Label(self, textvariable=self.status_var, relief="sunken", anchor="w", padding=6).pack(fill="x", side="bottom")

    # Build the account overview tab.
    def create_accounts_tab(self):
        tab = ttk.Frame(self.notebook, padding=12)
        self.notebook.add(tab, text="Account Overview")
        columns = ("account_number", "account_type", "balance", "status")
        self.accounts_tree = ttk.Treeview(tab, columns=columns, show="headings", height=14)
        for column, title in zip(columns, ("Account Number", "Type", "Balance (INR)", "Status")):
            self.accounts_tree.heading(column, text=title)
            self.accounts_tree.column(column, width=180, anchor="center")
        self.accounts_tree.pack(fill="both", expand=True)

    # Build the credit/debit transaction ledger tab.
    def create_ledger_tab(self):
        tab = ttk.Frame(self.notebook, padding=12)
        self.notebook.add(tab, text="Credit / Debit Ledger")
        toolbar = ttk.Frame(tab)
        toolbar.pack(fill="x", pady=(0, 8))
        ttk.Label(toolbar, text="Account:").pack(side="left")
        self.ledger_account_combo = ttk.Combobox(toolbar, textvariable=self.ledger_account_var, state="readonly", width=35)
        self.ledger_account_combo.pack(side="left", padx=8)
        self.ledger_account_combo.bind("<<ComboboxSelected>>", lambda event: self.load_ledger())
        ttk.Button(toolbar, text="Load Ledger", command=self.load_ledger).pack(side="left")

        columns = ("time", "channel", "location", "debit", "credit", "status")
        self.ledger_tree = ttk.Treeview(tab, columns=columns, show="headings", height=15)
        titles = ("Transaction Time", "Channel", "Location", "Debit (INR)", "Credit (INR)", "Status")
        for column, title in zip(columns, titles):
            self.ledger_tree.heading(column, text=title)
            self.ledger_tree.column(column, width=160, anchor="center")
        self.ledger_tree.pack(fill="both", expand=True)

    # Build the Net Banking money-transfer form tab.
    def create_transfer_tab(self):
        tab = ttk.Frame(self.notebook, padding=24)
        self.notebook.add(tab, text="Transfer Money")
        form = ttk.Frame(tab)
        form.pack(anchor="nw")

        self.create_form_row(form, 0, "Sender account:", self.sender_var, "sender")
        self.create_form_row(form, 1, "Beneficiary:", self.beneficiary_var, "beneficiary")
        self.create_form_row(form, 2, "Registered device:", self.device_var, "device")
        ttk.Label(form, text="Amount (INR):").grid(row=3, column=0, sticky="w", pady=8)
        ttk.Entry(form, textvariable=self.amount_var, width=38).grid(row=3, column=1, sticky="w", pady=8)
        ttk.Label(form, text="Transaction city:").grid(row=4, column=0, sticky="w", pady=8)
        ttk.Entry(form, textvariable=self.location_var, width=38).grid(row=4, column=1, sticky="w", pady=8)
        ttk.Button(form, text="Send Net Banking Transfer", command=self.submit_transfer).grid(
            row=5, column=1, sticky="w", pady=18
        )
        ttk.Label(
            tab,
            text="The transaction is validated and fraud-analysed by MySQL."
        ).pack(anchor="w", pady=12)

    # Create a labelled combobox row for the transfer form.
    def create_form_row(self, parent, row, label, variable, field_name):
        ttk.Label(parent, text=label).grid(row=row, column=0, sticky="w", pady=8)
        combo = ttk.Combobox(parent, textvariable=variable, state="readonly", width=52)
        combo.grid(row=row, column=1, sticky="w", pady=8)
        setattr(self, field_name + "_combo", combo)

    # Build the beneficiary and device information tab.
    def create_beneficiaries_tab(self):
        tab = ttk.Frame(self.notebook, padding=12)
        self.notebook.add(tab, text="Beneficiaries & Devices")
        left = ttk.LabelFrame(tab, text="Beneficiaries", padding=8)
        left.pack(side="left", fill="both", expand=True, padx=(0, 6))
        right = ttk.LabelFrame(tab, text="Registered Devices", padding=8)
        right.pack(side="left", fill="both", expand=True, padx=(6, 0))

        self.beneficiary_tree = ttk.Treeview(left, columns=("account", "added", "status"), show="headings")
        for column, title in zip(("account", "added", "status"), ("Account Number", "Added Date", "Status")):
            self.beneficiary_tree.heading(column, text=title)
            self.beneficiary_tree.column(column, width=150, anchor="center")
        self.beneficiary_tree.pack(fill="both", expand=True)

        self.device_tree = ttk.Treeview(right, columns=("name", "type", "registered", "status"), show="headings")
        for column, title in zip(("name", "type", "registered", "status"), ("Device", "Type", "Registered", "Status")):
            self.device_tree.heading(column, text=title)
            self.device_tree.column(column, width=130, anchor="center")
        self.device_tree.pack(fill="both", expand=True)

    # Load customer names for the demonstration customer selector.
    def load_customers(self):
        try:
            response = api_request("/customers")
            customer_rows = response["customers"]
            self.customers = {
                f"{row['customer_name']} (ID {row['customer_id']})": row for row in customer_rows
            }
            self.customer_combo["values"] = list(self.customers.keys())
            if self.customers:
                self.customer_var.set(next(iter(self.customers)))
                self.refresh_customer_data()
        except (RuntimeError, KeyError) as error:
            messagebox.showerror("FinWatch API", str(error))

    # Load accounts, ledger choices, beneficiaries, and devices for the selected customer.
    def refresh_customer_data(self):
        customer = self.customers.get(self.customer_var.get())
        if not customer:
            return
        try:
            customer_id = customer["customer_id"]
            accounts = api_request(f"/customers/{customer_id}/accounts")["accounts"]
            beneficiaries = api_request(f"/customers/{customer_id}/beneficiaries")["beneficiaries"]
            devices = api_request(f"/customers/{customer_id}/devices")["devices"]
            self.accounts = {f"{row['account_number']} (ID {row['account_id']})": row for row in accounts}
            self.beneficiaries = {
                f"{row['beneficiary_account']} (Account ID {row['receiver_account_id']})": row
                for row in beneficiaries if row["status"] == "Active" and row["receiver_account_id"] is not None
            }
            self.devices = {
                f"{row['device_name']} (ID {row['device_id']})": row
                for row in devices if row["status"] == "Active"
            }
            self.populate_accounts(accounts)
            self.populate_beneficiaries(beneficiaries)
            self.populate_devices(devices)
            self.update_form_choices(customer)
            self.status_var.set(f"Loaded data for {customer['customer_name']}.")
        except (RuntimeError, KeyError) as error:
            messagebox.showerror("FinWatch API", str(error))

    # Fill the account overview grid.
    def populate_accounts(self, accounts):
        self.clear_tree(self.accounts_tree)
        for account in accounts:
            self.accounts_tree.insert("", "end", values=(
                account["account_number"], account["account_type"], f"₹{account['balance']:,.2f}", account["status"]
            ))

    # Fill the beneficiary grid.
    def populate_beneficiaries(self, beneficiaries):
        self.clear_tree(self.beneficiary_tree)
        for beneficiary in beneficiaries:
            self.beneficiary_tree.insert("", "end", values=(
                beneficiary["beneficiary_account"], beneficiary["added_date"], beneficiary["status"]
            ))

    # Fill the device grid.
    def populate_devices(self, devices):
        self.clear_tree(self.device_tree)
        for device in devices:
            self.device_tree.insert("", "end", values=(
                device["device_name"], device["device_type"], device["registration_date"], device["status"]
            ))

    # Update combobox choices after a customer is selected.
    def update_form_choices(self, customer):
        account_choices = list(self.accounts.keys())
        self.ledger_account_combo["values"] = account_choices
        self.sender_combo["values"] = account_choices
        self.beneficiary_combo["values"] = list(self.beneficiaries.keys())
        self.device_combo["values"] = list(self.devices.keys())
        if account_choices:
            self.ledger_account_var.set(account_choices[0])
            self.sender_var.set(account_choices[0])
            self.load_ledger()
        if self.beneficiaries:
            self.beneficiary_var.set(next(iter(self.beneficiaries)))
        if self.devices:
            self.device_var.set(next(iter(self.devices)))
        self.location_var.set(customer["city"])

    # Load and display the selected account's debit/credit ledger.
    def load_ledger(self):
        account = self.accounts.get(self.ledger_account_var.get())
        if not account:
            return
        try:
            ledger = api_request(f"/accounts/{account['account_id']}/ledger")["ledger"]
            self.clear_tree(self.ledger_tree)
            for row in ledger:
                debit = f"₹{row['debit_amount']:,.2f}" if row["debit_amount"] else "-"
                credit = f"₹{row['credit_amount']:,.2f}" if row["credit_amount"] else "-"
                self.ledger_tree.insert("", "end", values=(
                    row["transaction_time"], row["transaction_type"], row["location"], debit, credit, row["status"]
                ))
        except (RuntimeError, KeyError) as error:
            messagebox.showerror("FinWatch API", str(error))

    # Submit a Net Banking transfer through the Flask API.
    def submit_transfer(self):
        customer = self.customers.get(self.customer_var.get())
        sender = self.accounts.get(self.sender_var.get())
        beneficiary = self.beneficiaries.get(self.beneficiary_var.get())
        device = self.devices.get(self.device_var.get())
        if not customer or not sender or not beneficiary or not device:
            messagebox.showwarning("Missing information", "Choose a customer, sender account, beneficiary, and device.")
            return
        try:
            amount = float(self.amount_var.get())
            if amount <= 0:
                raise ValueError
        except ValueError:
            messagebox.showwarning("Invalid amount", "Enter a positive numeric amount.")
            return

        payment = {
            "customer_id": customer["customer_id"],
            "sender_account_id": sender["account_id"],
            "receiver_account_id": beneficiary["receiver_account_id"],
            "amount": amount,
            "transaction_time": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            "location": self.location_var.get().strip(),
            "device_id": device["device_id"],
        }
        try:
            response = api_request("/netbanking/transfers", method="POST", body=payment)
            result = response["transaction"]
            message = (
                f"Transaction ID: {result['transaction_id']}\n"
                f"Risk score: {result['risk_score']}\n"
                f"Severity: {result['severity']}"
            )
            if result.get("detection_reason"):
                message += "\nFraud checks: " + result["detection_reason"]
            messagebox.showinfo("Transfer completed", message)
            self.amount_var.set("")
            self.refresh_customer_data()
        except (RuntimeError, KeyError) as error:
            messagebox.showerror("Transfer failed", str(error))

    # Remove all existing rows from a Treeview widget.
    @staticmethod
    def clear_tree(tree):
        for item in tree.get_children():
            tree.delete(item)


# Start the Tkinter event loop when this file is run directly.
if __name__ == "__main__":
    NetBankingApp().mainloop()
