const path = require('path');
const { DatabaseSync } = require('node:sqlite');

const db = new DatabaseSync(path.join(__dirname, 'digitalhospital.db'));
db.exec('PRAGMA foreign_keys = ON');

module.exports = db;
