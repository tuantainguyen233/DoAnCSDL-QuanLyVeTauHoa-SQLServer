const { sql, getPool } = require('../config/db');
const { mapSqlError } = require('../services/sqlErrorMapper');

exports.refundTicket = async (req, res) => {
  try {
    const { ve_id, ly_do, ca_id } = req.body;
    const pool = await getPool();
    const result = await pool.request()
      .input('ve_id', sql.BigInt, ve_id)
      .input('ly_do', sql.NVarChar(255), ly_do || null)
      .input('nhan_vien_id', sql.BigInt, req.user.vai_tro === 'A03' ? req.user.id : null)
      .input('ca_id', sql.BigInt, ca_id || null)
      .input('nguoi_thuc_hien_id', sql.BigInt, req.user.id)
      .execute('dbo.sp_hoan_ve');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'Hoàn vé thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.exchangeTicket = async (req, res) => {
  try {
    const pool = await getPool();
    const result = await pool.request()
      .input('ve_cu_id', sql.BigInt, req.body.ve_cu_id)
      .input('chuyen_tau_moi_id', sql.BigInt, req.body.chuyen_tau_moi_id)
      .input('cho_ngoi_moi_id', sql.BigInt, req.body.cho_ngoi_moi_id)
      .input('ga_di_moi_id', sql.BigInt, req.body.ga_di_moi_id)
      .input('ga_den_moi_id', sql.BigInt, req.body.ga_den_moi_id)
      .input('nhan_vien_id', sql.BigInt, req.user.id)
      .input('ca_id', sql.BigInt, req.body.ca_id || null)
      .input('ly_do', sql.NVarChar(255), req.body.ly_do || null)
      .input('nguoi_thuc_hien_id', sql.BigInt, req.user.id)
      .execute('dbo.sp_doi_ve');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'Đổi vé thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.checkinTicket = async (req, res) => {
  try {
    const { ma_ve } = req.body;
    const pool = await getPool();
    const result = await pool.request()
      .input('ma_ve', sql.VarChar(30), ma_ve)
      .input('nhan_vien_id', sql.BigInt, req.user.id)
      .execute('dbo.sp_soat_ve');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'Soát vé thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.openShift = async (req, res) => {
  try {
    const { ga_id, tien_dau_ca } = req.body;
    const pool = await getPool();
    const result = await pool.request()
      .input('nhan_vien_id', sql.BigInt, req.user.id)
      .input('ga_id', sql.BigInt, ga_id)
      .input('tien_dau_ca', sql.Decimal(18, 0), tien_dau_ca)
      .execute('dbo.sp_mo_ca');

    return res.status(201).json({ success: true, data: result.recordset, error_code: null, message: 'Mở ca bán vé thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.closeShift = async (req, res) => {
  try {
    const { ca_id, tien_kiem_dem } = req.body;
    const pool = await getPool();
    const result = await pool.request()
      .input('ca_id', sql.BigInt, ca_id)
      .input('nhan_vien_id', sql.BigInt, req.user.id)
      .input('tien_kiem_dem', sql.Decimal(18, 0), tien_kiem_dem)
      .execute('dbo.sp_dong_ca');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'Đóng và đối soát ca thành công.' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.getReports = async (req, res) => {
  try {
    const pool = await getPool();
    const [revenue, occupancy] = await Promise.all([
      pool.request().query(`SELECT * FROM dbo.v_doanh_thu_ngay_tuyen`),
      pool.request().query(`SELECT * FROM dbo.v_ty_le_lap_day_doan`)
    ]);
    return res.json({
      success: true,
      data: { doanh_thu: revenue.recordset, lap_day_doan: occupancy.recordset },
      error_code: null,
      message: 'OK'
    });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};
