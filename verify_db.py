import sqlite3

conn = sqlite3.connect("digitalhospital.db")
cur = conn.cursor()

tables = [row[0] for row in cur.execute(
    "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name"
).fetchall()]
print("Tables:", ", ".join(tables))

for table in ["Users", "Doctors", "Patients", "Appointments", "MedicalRecords", "Payments"]:
    count = cur.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
    print(f"{table}: {count}")

conn.close()
