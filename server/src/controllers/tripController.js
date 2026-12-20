const { sql, getPool } = require('../config/db');
const { mapSqlError } = require('../services/sqlErrorMapper');

exports.getStations = async (req, res) => {
  try {
    const pool = await getPool();
    const result = await pool.request().query(`
      SELECT g.id, g.ma_ga, g.ten_ga, t.ten_tinh, g.dia_chi
      FROM dbo.ga_tau g
      JOIN dbo.tinh_tp t ON t.id = g.tinh_tp_id
      WHERE g.trang_thai = 'HOAT_DONG'
      ORDER BY g.id
    `);
    return res.json({ success: true, data: result.recordset, error_code: null, message: 'OK' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.searchTrips = async (req, res) => {
  try {
    const { ga_di_id, ga_den_id, ngay_di } = req.query;
    const pool = await getPool();
    const result = await pool.request()
      .input('ga_di_id', sql.BigInt, ga_di_id)
      .input('ga_den_id', sql.BigInt, ga_den_id)
      .input('ngay_di', sql.Date, ngay_di)
      .query(`
        SELECT ct.id, ct.mac_tau, ct.ngay_khoi_hanh, ct.trang_thai,
               lt_di.gio_di AS gio_roi_ga_di, lt_den.gio_den AS gio_den_ga_den,
               (lt_den.km_tich_luy - lt_di.km_tich_luy) AS cu_ly_km
        FROM dbo.chuyen_tau ct
        JOIN dbo.lich_trinh_ga lt_di  ON lt_di.chuyen_tau_id  = ct.id AND lt_di.ga_id  = @ga_di_id
        JOIN dbo.lich_trinh_ga lt_den ON lt_den.chuyen_tau_id = ct.id AND lt_den.ga_id = @ga_den_id
        WHERE ct.trang_thai = 'MO_BAN'
          AND lt_di.thu_tu_dung < lt_den.thu_tu_dung
          AND CAST(lt_di.gio_di AS DATE) = @ngay_di
        ORDER BY lt_di.gio_di
      `);

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'OK' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.getSeats = async (req, res) => {
  try {
    const chuyenTauId = Number(req.params.id);
    const { ga_di_id, ga_den_id } = req.query;
    const pool = await getPool();

    // Gọi trực tiếp Stored Procedure của Phần 3
    const result = await pool.request()
      .input('chuyen_tau_id', sql.BigInt, chuyenTauId)
      .input('ga_di_id', sql.BigInt, Number(ga_di_id))
      .input('ga_den_id', sql.BigInt, Number(ga_den_id))
      .execute('dbo.sp_tim_cho_trong');

    return res.json({ success: true, data: result.recordset, error_code: null, message: 'OK' });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};
