# Web Portal Test Plan

| Test | Action | Expected result |
|---|---|---|
| Login and OTP | Use any username/password, then any six digits. | Customer dashboard opens; a login-history row is stored. |
| Session protection | Open `/dashboard` after logout. | Redirect to login. |
| Account display | Log in as `rahul.sharma@example.com`. | Account type, Indian-format balance, IFSC, branch, and status show. |
| Statement | Open an account statement. | Latest ten sender/receiver entries appear newest first; CSV downloads. |
| IMPS validation | Try an amount above ₹5,00,000. | Stored procedure rejects the transfer. |
| RTGS validation | Try under ₹2,00,000. | Stored procedure rejects the transfer. |
| Direct transfer | Enter mismatched account numbers. | Friendly mismatch message appears. |
| Beneficiary | Add then remove a beneficiary. | Row is added then soft-deactivated. |
| Fraud | Submit a high-value night/new-device transfer through the demo setup. | Alert is written by SQL; High risk is Pending. |
| Analyst | Approve or reject a Pending transaction. | Balances/status update through stored procedure. |
| Concurrent safety | Submit two transfers whose combined value exceeds balance. | One succeeds/holds; the other rolls back with insufficient balance. |
