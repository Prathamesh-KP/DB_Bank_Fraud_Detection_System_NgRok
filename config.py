"""Configuration for the local FinWatch Framework portal."""
import os
from dotenv import load_dotenv

# Always load the .env file beside this config file, even when Python starts from another folder.
load_dotenv(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env"))

DB_CONFIG = {
    "host": os.getenv("FINWATCH_DB_HOST", "127.0.0.1"),
    "port": int(os.getenv("FINWATCH_DB_PORT", "3306")),
    "user": os.getenv("FINWATCH_DB_USER", "root"),
    "password": os.getenv("FINWATCH_DB_PASSWORD", ""),
    "database": os.getenv("FINWATCH_DB_NAME", "finwatch_db"),
}
SECRET_KEY = os.getenv("SECRET_KEY", "change-this-local-demo-secret")
# Use 0.0.0.0 only for a local Wi-Fi demonstration with the Android phone.
APP_HOST = os.getenv("FINWATCH_APP_HOST", "127.0.0.1")
