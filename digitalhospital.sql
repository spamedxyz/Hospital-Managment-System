-- DIGITAL HOSPITAL DATABASE PROJECT (Final SQLite Version)
PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS Payments;
DROP TABLE IF EXISTS MedicalRecords;
DROP TABLE IF EXISTS Appointments;
DROP TABLE IF EXISTS Patients;
DROP TABLE IF EXISTS Doctors;
DROP TABLE IF EXISTS Departments;
DROP TABLE IF EXISTS Users;

-- 1) Core identity table
CREATE TABLE Users (
    user_id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT NOT NULL UNIQUE,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL CHECK(role IN ('patient','doctor','admin')),
    phone_number TEXT NOT NULL UNIQUE,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 2) Normalized lookup table for doctor departments
CREATE TABLE Departments (
    department_id INTEGER PRIMARY KEY AUTOINCREMENT,
    department_name TEXT NOT NULL UNIQUE
);

-- 3) Doctors table
CREATE TABLE Doctors (
    doctor_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL UNIQUE,
    department_id INTEGER NOT NULL,
    license_number TEXT NOT NULL UNIQUE,
    years_of_experience INTEGER NOT NULL DEFAULT 0 CHECK(years_of_experience >= 0),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (department_id) REFERENCES Departments(department_id) ON DELETE RESTRICT
);

-- 4) Patients table
CREATE TABLE Patients (
    patient_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL UNIQUE,
    blood_group TEXT CHECK(blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    emergency_contact TEXT,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 5) Appointment transactions
CREATE TABLE Appointments (
    appointment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    patient_id INTEGER NOT NULL,
    doctor_id INTEGER NOT NULL,
    appointment_date TEXT NOT NULL, -- YYYY-MM-DD
    appointment_time TEXT NOT NULL, -- HH:MM
    reason TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK(status IN ('pending','accepted','rejected','completed')),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id) ON DELETE CASCADE,
    FOREIGN KEY (doctor_id) REFERENCES Doctors(doctor_id) ON DELETE CASCADE,
    UNIQUE(patient_id, doctor_id, appointment_date, appointment_time)
);

-- 6) Clinical records for completed visits
CREATE TABLE MedicalRecords (
    record_id INTEGER PRIMARY KEY AUTOINCREMENT,
    appointment_id INTEGER NOT NULL UNIQUE,
    diagnosis TEXT NOT NULL,
    prescription TEXT,
    notes TEXT,
    recorded_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (appointment_id) REFERENCES Appointments(appointment_id) ON DELETE CASCADE
);

-- 7) Payment details
CREATE TABLE Payments (
    payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    appointment_id INTEGER NOT NULL UNIQUE,
    amount REAL NOT NULL CHECK(amount >= 0),
    payment_method TEXT NOT NULL CHECK(payment_method IN ('cash','card','online')),
    payment_status TEXT NOT NULL DEFAULT 'unpaid'
        CHECK(payment_status IN ('unpaid','paid','refunded')),
    paid_at TEXT,
    FOREIGN KEY (appointment_id) REFERENCES Appointments(appointment_id) ON DELETE CASCADE
);

-- Performance indexes
CREATE INDEX idx_users_role ON Users(role);
CREATE INDEX idx_doctors_department ON Doctors(department_id);
CREATE INDEX idx_appointments_patient ON Appointments(patient_id);
CREATE INDEX idx_appointments_doctor_date ON Appointments(doctor_id, appointment_date);

-- --------------------------
-- SAMPLE DATA
-- --------------------------
INSERT INTO Departments(department_name) VALUES
('Cardiology'),
('Neurology'),
('Orthopedics');

INSERT INTO Users(username, email, password_hash, role, phone_number) VALUES
('ali_patient', 'ali@gmail.com', 'hash_ali_123', 'patient', '03001234567'),
('dr_ahmed', 'ahmed@gmail.com', 'hash_doc_abc', 'doctor', '03111222333'),
('dr_sara', 'sara@gmail.com', 'hash_doc_xyz', 'doctor', '03221222444');

INSERT INTO Patients(user_id, blood_group, emergency_contact) VALUES
(1, 'B+', 'Ayesha:03009998888');

INSERT INTO Doctors(user_id, department_id, license_number, years_of_experience) VALUES
(2, 1, 'LIC1001', 12),
(3, 2, 'LIC1002', 8);

INSERT INTO Appointments(patient_id, doctor_id, appointment_date, appointment_time, reason, status) VALUES
(1, 1, '2026-05-20', '14:00', 'Chest pain follow-up', 'accepted'),
(1, 2, '2026-05-21', '11:00', 'Migraine consultation', 'pending');

INSERT INTO MedicalRecords(appointment_id, diagnosis, prescription, notes) VALUES
(1, 'Mild hypertension', 'Amlodipine 5mg', 'Reduce salt intake and walk 30 mins daily');

INSERT INTO Payments(appointment_id, amount, payment_method, payment_status, paid_at) VALUES
(1, 2500.00, 'card', 'paid', '2026-05-20 15:10:00'),
(2, 1800.00, 'online', 'unpaid', NULL);

-- --------------------------
-- USE CASE QUERIES (Minimum 4)
-- --------------------------

-- Use Case 1: Patient checks all his/her appointments with doctor and department details
SELECT a.appointment_id,
       a.appointment_date,
       a.appointment_time,
       a.status,
       u.username AS doctor_name,
       dep.department_name
FROM Appointments a
JOIN Doctors d ON a.doctor_id = d.doctor_id
JOIN Users u ON d.user_id = u.user_id
JOIN Departments dep ON d.department_id = dep.department_id
WHERE a.patient_id = 1
ORDER BY a.appointment_date, a.appointment_time;

-- Use Case 2: Count appointments per doctor this semester (or date range)
SELECT u.username AS doctor_name,
       dep.department_name,
       COUNT(a.appointment_id) AS total_appointments
FROM Doctors d
JOIN Users u ON d.user_id = u.user_id
JOIN Departments dep ON d.department_id = dep.department_id
LEFT JOIN Appointments a ON d.doctor_id = a.doctor_id
GROUP BY d.doctor_id
ORDER BY total_appointments DESC;

-- Use Case 3: Revenue report by department (paid appointments only)
SELECT dep.department_name,
       ROUND(SUM(CASE WHEN p.payment_status = 'paid' THEN p.amount ELSE 0 END), 2) AS total_revenue
FROM Departments dep
JOIN Doctors d ON dep.department_id = d.department_id
JOIN Appointments a ON d.doctor_id = a.doctor_id
JOIN Payments p ON a.appointment_id = p.appointment_id
GROUP BY dep.department_id
ORDER BY total_revenue DESC;

-- Use Case 4: Receptionist marks an appointment as completed and paid
UPDATE Appointments
SET status = 'completed'
WHERE appointment_id = 2;

UPDATE Payments
SET payment_status = 'paid',
    paid_at = CURRENT_TIMESTAMP
WHERE appointment_id = 2;

-- Verify updates
SELECT a.appointment_id, a.status, p.payment_status, p.paid_at
FROM Appointments a
JOIN Payments p ON a.appointment_id = p.appointment_id
WHERE a.appointment_id = 2;

