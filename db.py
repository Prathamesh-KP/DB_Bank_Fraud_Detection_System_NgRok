"""Small plain-SQL MySQL helper; no ORM is used in this project."""
import mysql.connector
from config import DB_CONFIG

def get_connection():
    return mysql.connector.connect(**DB_CONFIG)

def fetch_all(sql, values=()):
    connection = get_connection(); cursor = connection.cursor(dictionary=True)
    try:
        cursor.execute(sql, values); return cursor.fetchall()
    finally:
        cursor.close(); connection.close()

def fetch_one(sql, values=()):
    rows = fetch_all(sql, values)
    return rows[0] if rows else None
