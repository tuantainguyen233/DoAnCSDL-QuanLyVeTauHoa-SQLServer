const { sql, getPool } = require('../config/db');
const { mapSqlError } = require('../services/sqlErrorMapper');

exports.createHold = async (req, res) => {
  try {
    const { chuyen_tau_id, ga_di_id, ga_den_id, ho_ten_nguoi_dat, sdt_lien_he, email, kenh_ban, ca_ban_ve_id, hanh_khach_json, danh_sach_ve_json } = req.body;
    const pool = await getPool();

    // SP tự quản lý BEGIN TRAN / ROLLBACK và gọi sp_set_session_context từ @nguoi_thuc_hien_id
    const result = await pool.request()
      .input('nguoi_thuc_hien_id', sql.BigInt, req.user.id)
      .input('chuyen_tau_id', sql.BigInt, chuyen_tau_id)
      .input('ga_di_id', sql.BigInt, ga_di_id)
      .input('ga_den_id', sql.BigInt, ga_den_id)
      .input('ho_ten_nguoi_dat', sql.NVarChar(100), ho_ten_nguoi_dat)
      .input('sdt_lien_he', sql.VarChar(15), sdt_lien_he)
      .input('email', sql.NVarChar(150), email || null)
      .input('kenh_ban', sql.VarChar(20), kenh_ban || (req.user.vai_tro === 'A03' ? 'TAI_QUAY' : 'ONLINE'))
      .input('ca_ban_ve_id', sql.BigInt, ca_ban_ve_id || null)
      .input('danh_sach_ve_json', sql.NVarChar(sql.MAX), JSON.stringify(danh_sach_ve_json))
      .execute('dbo.sp_tao_giu_cho');

    return res.status(201).json({ success: true, data: result.recordset, error_code: null, message: 'Giữ chỗ thành công trong 10 phút.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.confirmPayment = async (req, res) => {
  try {
    const { don_id, phuong_thuc, ca_id } = req.body;
    const requestKey = req.headers['idempotency-key'] || req.body.request_key;
    if (!requestKey) {
      return res.status(400).json({ success: false, data: null, error_code: 'ERR_MISSING_REQUEST_KEY', message: 'Bắt buộc truyền Idempotency-Key.' });
    }

    const pool = await getPool();
    const result = await pool.request()
      .input('don_id', sql.BigInt, don_id)
      .input('phuong_thuc', sql.VarChar(30), phuong_thuc)
      .input('request_key', sql.VarChar(100), requestKey)
      .input('ca_id', sql.BigInt, ca_id || null)
      .input('nguoi_thuc_hien_id', sql.BigInt, req.user.id)
      .execute('dbo.sp_xac_nhan_thanh_toan');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'Thanh toán và xuất vé thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.getMyOrders = async (req, res) => {
  try {
    const pool = await getPool();
    const { ma_ve } = req.query;

    // A03 có thể tra cứu theo mã vé; A04 chỉ xem được đơn của chính mình
    if (req.user.vai_tro === 'A03' && ma_ve) {
      const result = await pool.request()
        .input('ma_ve', sql.VarChar(30), ma_ve)
        .query(`SELECT * FROM dbo.ve WHERE ma_ve = @ma_ve`);
      return res.json({ success: true, data: result.recordset, error_code: null, message: 'OK' });
    }

    const result = await pool.request()
      .input('nguoi_dat_id', sql.BigInt, req.user.id)
      .query(`
        SELECT d.id AS don_id, d.ma_don, d.tong_tien, d.trang_thai AS trang_thai_don, d.het_han_luc, d.tao_luc,
               v.id AS ve_id, v.ma_ve, v.ho_ten_hk, v.gia_ve, v.trang_thai AS trang_thai_ve
        FROM dbo.don_dat_ve d
        LEFT JOIN dbo.ve v ON v.don_dat_ve_id = d.id
        WHERE d.nguoi_dat_id = @nguoi_dat_id
        ORDER BY d.tao_luc DESC
      `);

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'OK' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};
