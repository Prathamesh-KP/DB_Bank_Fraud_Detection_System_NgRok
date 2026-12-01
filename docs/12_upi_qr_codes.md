# DB Bank UPI QR Codes

SQL migration 19 creates one active UPI ID for each of the ten demo customers. The UPI ID format is customer.name@dbbank.

Each customer has a QR image in static/qrcodes and the same QR images are packaged in the Android app assets. The QR content follows the simple UPI payment format:

upi://pay?pa=customer.name@dbbank&pn=Customer Name&cu=INR

Customers can open My QR and UPI ID from the website sidebar or Android home dashboard. A payment sender can scan the QR code or type its UPI ID in the mobile app.
