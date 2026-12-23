const sql = require('mssql'); //import thu vien, luu thu vien vao bien sql, nodejs vs sql
require('dotenv').config(); //doc file .env, nap .env

const dbConfig = {
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  server: process.env.DB_SERVER,
  port: Number(process.env.DB_PORT) || 1433,
  database: process.env.DB_NAME || 'quan_ly_ve_tau_hoa',
  options: {
    encrypt: false, // Local dev SQL Server 2022
    trustServerCertificate: true
  },
  pool: {
    max: 15,
    min: 0,
    idleTimeoutMillis: 30000
  }
};

let poolPromise = null;

async function getPool() {
  if (!poolPromise) {
    poolPromise = sql.connect(dbConfig).catch((err) => {
      poolPromise = null;
      throw err;
    });
  }
  return poolPromise;
}

module.exports = { sql, getPool };
