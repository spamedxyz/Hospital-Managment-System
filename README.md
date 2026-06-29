# Hospital Management System

A Digital Hospital Management System for managing users, doctors, patients, appointments, treatment records, payments, and patient metric uploads.

## Features

- Patient and doctor registration
- Login with JWT authentication
- Doctor search by name or department
- Appointment booking and appointment history
- SQLite database with normalized hospital tables
- JSON metrics upload for the dashboard

## Tech Stack

- Node.js
- Express.js
- SQLite
- HTML, CSS, and JavaScript

## Setup

1. Install dependencies:

```bash
npm install
```

2. Create your environment file:

```bash
cp .env.example .env
```

3. Start the app:

```bash
npm start
```

4. Open the app:

```text
http://localhost:3000
```

## Database

The project includes:

- `digitalhospital.db` as the ready-to-use SQLite database
- `digitalhospital.sql` as the SQL schema and sample data
- `verify_db.py` to quickly verify the database tables and row counts

Run:

```bash
npm run check:db
```

## Notes

Uploaded runtime files are ignored by Git. Keep `uploads/.gitkeep` so the upload folder exists after cloning.
