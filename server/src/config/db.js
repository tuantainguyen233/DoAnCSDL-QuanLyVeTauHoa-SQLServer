const sql = require('mssql');
require('dotenv').config();

// Hỗ trợ cả hai cách cấu hình:
// 1) Named Instance Windows: DB_SERVER=LAPTOP-PS0HPMGK và DB_INSTANCE=TEST01 (hoặc DB_SERVER=LAPTOP-PS0HPMGK\TEST01)
//    -> Lưu ý: KHÔNG truyền `port` song song với `instanceName` vì tedious sẽ bỏ qua instanceName nếu có port.
// 2) TCP Port cố định: DB_SERVER=localhost, DB_PORT=1433 (DB_INSTANCE để trống).
let serverHost = (process.env.DB_SERVER || 'localhost').trim();
let instanceName = (process.env.DB_INSTANCE || '').trim();

if (!instanceName && serverHost.includes('\\')) {
  const [hostPart, instancePart] = serverHost.split('\\');
  serverHost = hostPart;
  instanceName = instancePart;
}

const dbConfig = {
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  server: serverHost,
  database: process.env.DB_NAME || 'quan_ly_ve_tau_hoa',
  options: {
    encrypt: false, // Local dev SQL Server 2022
    trustServerCertificate: true,
    ...(instanceName ? { instanceName } : {})
  },
  pool: {
    max: 15,
    min: 0,
    idleTimeoutMillis: 30000
  }
};

// Chỉ gán port khi KHÔNG dùng instanceName
if (!instanceName && process.env.DB_PORT) {
  dbConfig.port = Number(process.env.DB_PORT);
} else if (!instanceName) {
  dbConfig.port = 1433;
}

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
