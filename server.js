const fs = require('fs');
const path = require('path');
require('dotenv').config();
const express = require('express');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const cors = require('cors');
const multer = require('multer');
const { DatabaseSync } = require('node:sqlite');

const app = express();
const PORT = process.env.PORT || 3000;
const SECRET_KEY = process.env.JWT_SECRET || 'change-this-secret';
const DB_PATH = path.join(__dirname, 'digitalhospital.db');

const db = new DatabaseSync(DB_PATH);
db.exec('PRAGMA foreign_keys = ON');

const upload = multer({ dest: path.join(__dirname, 'uploads') });

app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(cors());
app.use(express.static(__dirname));

function run(statement, params = []) {
    return db.prepare(statement).run(...params);
}

function get(statement, params = []) {
    return db.prepare(statement).get(...params);
}

function all(statement, params = []) {
    return db.prepare(statement).all(...params);
}

function authenticate(req, res, next) {
    const token = req.headers.authorization?.split(' ')[1];
    if (!token) {
        return res.status(401).json({ error: 'Unauthorized: No token provided' });
    }

    try {
        req.user = jwt.verify(token, SECRET_KEY);
        next();
    } catch (error) {
        return res.status(401).json({ error: 'Unauthorized: Invalid token' });
    }
}

app.get('/signup', (req, res) => {
    res.sendFile(path.join(__dirname, 'signup.html'));
});

app.get('/login', (req, res) => {
    res.sendFile(path.join(__dirname, 'login.html'));
});

app.post('/register', async (req, res) => {
    const { username, email, password, role, phone_number, specialty, licenseNumber } = req.body;

    if (!username || !email || !password || !role || !phone_number) {
        return res.status(400).json({ error: 'Please fill all required fields.' });
    }

    try {
        const hashedPassword = await bcrypt.hash(password, 10);
        const result = run(
            `INSERT INTO Users (username, email, password_hash, role, phone_number)
             VALUES (?, ?, ?, ?, ?)`,
            [username, email, hashedPassword, role, phone_number]
        );

        if (role === 'doctor') {
            const departmentName = specialty || 'General Medicine';
            run('INSERT OR IGNORE INTO Departments (department_name) VALUES (?)', [departmentName]);
            const department = get('SELECT department_id FROM Departments WHERE department_name = ?', [departmentName]);

            run(
                `INSERT INTO Doctors (user_id, department_id, license_number)
                 VALUES (?, ?, ?)`,
                [result.lastInsertRowid, department.department_id, licenseNumber || `LIC-${result.lastInsertRowid}`]
            );

            return res.status(201).json({ message: 'Doctor registered successfully!' });
        }

        if (role === 'patient') {
            run('INSERT INTO Patients (user_id) VALUES (?)', [result.lastInsertRowid]);
            return res.status(201).json({ message: 'Patient registered successfully!' });
        }

        return res.status(400).json({ error: 'Invalid role selected.' });
    } catch (error) {
        if (String(error.message).includes('UNIQUE constraint failed')) {
            return res.status(400).json({ error: 'Username, email, phone, or license number already exists.' });
        }
        console.error('Registration error:', error);
        return res.status(500).json({ error: 'Registration failed.' });
    }
});

app.post('/login', async (req, res) => {
    const { email, password, role } = req.body;

    try {
        const user = get('SELECT * FROM Users WHERE email = ? AND role = ?', [email, role]);
        if (!user) {
            return res.status(400).json({ error: 'No user found with that email and role.' });
        }

        const match = await bcrypt.compare(password, user.password_hash);
        if (!match) {
            return res.status(401).json({ error: 'Incorrect password.' });
        }

        const token = jwt.sign({ user_id: user.user_id, role: user.role }, SECRET_KEY, { expiresIn: '1h' });
        return res.json({ success: true, name: user.username, token });
    } catch (error) {
        console.error('Login error:', error);
        return res.status(500).json({ error: 'Internal server error.' });
    }
});

app.get('/api/user', authenticate, (req, res) => {
    const user = get('SELECT username FROM Users WHERE user_id = ?', [req.user.user_id]);
    if (!user) {
        return res.status(404).json({ error: 'User not found' });
    }

    return res.json({ name: user.username });
});

app.post('/upload', upload.single('file'), (req, res) => {
    if (!req.file) {
        return res.status(400).json({ error: 'Please upload a JSON file.' });
    }

    if (req.file.mimetype !== 'application/json') {
        fs.unlink(req.file.path, () => {});
        return res.status(400).json({ error: 'Invalid file format. Please upload a JSON file.' });
    }

    fs.readFile(req.file.path, 'utf8', (error, data) => {
        fs.unlink(req.file.path, () => {});

        if (error) {
            return res.status(500).json({ error: 'Error reading file.' });
        }

        try {
            return res.status(200).json(JSON.parse(data));
        } catch (parseError) {
            return res.status(400).json({ error: 'Uploaded file is not valid JSON.' });
        }
    });
});

app.get('/search-doctors', (req, res) => {
    const query = `%${req.query.query || ''}%`;
    const doctors = all(
        `SELECT u.username, dep.department_name AS specialty, d.doctor_id
         FROM Doctors d
         INNER JOIN Users u ON u.user_id = d.user_id
         INNER JOIN Departments dep ON dep.department_id = d.department_id
         WHERE u.username LIKE ? OR dep.department_name LIKE ?
         ORDER BY u.username`,
        [query, query]
    );

    return res.json(doctors);
});

app.post('/book-appointment', authenticate, (req, res) => {
    const { doctorId, date, time } = req.body;

    if (!doctorId || !date || !time) {
        return res.status(400).json({ error: 'Doctor, date, and time are required.' });
    }

    try {
        const patient = get('SELECT patient_id FROM Patients WHERE user_id = ?', [req.user.user_id]);
        if (!patient) {
            return res.status(400).json({ error: 'Only patients can book appointments.' });
        }

        run(
            `INSERT INTO Appointments (patient_id, doctor_id, appointment_date, appointment_time, reason)
             VALUES (?, ?, ?, ?, ?)`,
            [patient.patient_id, doctorId, date, time, 'General consultation']
        );

        return res.status(201).json({ message: 'Appointment booked successfully!' });
    } catch (error) {
        if (String(error.message).includes('UNIQUE constraint failed')) {
            return res.status(400).json({ error: 'You already have an appointment with this doctor at the given time.' });
        }
        console.error('Appointment booking error:', error);
        return res.status(500).json({ error: 'Error booking appointment.' });
    }
});

app.get('/your-appointments', authenticate, (req, res) => {
    try {
        const appointments = all(
            `SELECT a.appointment_id,
                    a.appointment_date AS date,
                    a.appointment_time AS time,
                    a.status,
                    u.username AS doctorName
             FROM Appointments a
             JOIN Doctors d ON a.doctor_id = d.doctor_id
             JOIN Users u ON d.user_id = u.user_id
             JOIN Patients p ON a.patient_id = p.patient_id
             WHERE p.user_id = ?
             ORDER BY a.appointment_date, a.appointment_time`,
            [req.user.user_id]
        );

        return res.status(200).json(appointments);
    } catch (error) {
        console.error('Error fetching appointments:', error);
        return res.status(500).json({ error: 'Error fetching appointments.' });
    }
});

app.listen(PORT, () => {
    console.log(`Server is running on http://localhost:${PORT}`);
});
