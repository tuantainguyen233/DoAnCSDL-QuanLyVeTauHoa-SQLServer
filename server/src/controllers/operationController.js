const { sql, getPool } = require('../config/db');
const { sendSqlError } = require('../services/sqlErrorMapper');

exports.refundTicket = async (req, res) => {
  try {
    const veId = req.body.ve_id;
    const lyDo = req.body.ly_do || null;
    const caBanVeId = req.body.ca_ban_ve_id ?? req.body.ca_id ?? null;

    if (!veId) {
      return res.status(400).json({
        success: false,
        data: null,
        code: 'ERR_DU_LIEU_DAU_VAO',
        error_code: 'ERR_DU_LIEU_DAU_VAO',
        message: 'Phải cung cấp ve_id cần hoàn.',
        sqlErrorNumber: null
      });
    }

    const pool = await getPool();

    // Vá lỗ hổng IDOR: nếu là hành khách A04 thì bắt buộc kiểm tra chủ sở hữu vé trước khi gọi SP
    if (req.user.vai_tro === 'A04') {
      const ownerCheck = await pool.request()
        .input('ve_id', sql.BigInt, Number(veId))
        .query(`
          SELECT v.id AS ve_id, d.nguoi_dat_id
          FROM dbo.ve AS v
          INNER JOIN dbo.don_dat_ve AS d ON d.id = v.don_dat_ve_id
          WHERE v.id = @ve_id
        `);

      const row = ownerCheck.recordset[0];
      if (!row) {
        return res.status(404).json({
          success: false,
          data: null,
          code: 'ERR_KHONG_TIM_THAY',
          error_code: 'ERR_KHONG_TIM_THAY',
          message: 'Không tìm thấy vé theo ve_id đã cung cấp.',
          sqlErrorNumber: 50008
        });
      }

      if (Number(row.nguoi_dat_id) !== Number(req.user.id)) {
        return res.status(403).json({
          success: false,
          data: null,
          code: 'ERR_FORBIDDEN',
          error_code: 'ERR_FORBIDDEN',
          message: 'Bạn không có quyền hoàn vé thuộc đơn của người khác.',
          sqlErrorNumber: null
        });
      }
    }

    const isStaff = req.user.vai_tro === 'A01' || req.user.vai_tro === 'A03';
    const result = await pool.request()
      .input('ve_id', sql.BigInt, Number(veId))
      .input('ly_do', sql.NVarChar(255), lyDo)
      .input('nhan_vien_duyet_id', sql.BigInt, isStaff ? Number(req.user.id) : null)
      .input('ca_ban_ve_id', sql.BigInt, isStaff && caBanVeId ? Number(caBanVeId) : null)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_hoan_ve');

    return res.json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Hoàn vé thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.exchangeTicket = async (req, res) => {
  try {
    const caBanVeId = req.body.ca_ban_ve_id ?? req.body.ca_id ?? null;
    const pool = await getPool();
    const result = await pool.request()
      .input('ve_cu_id', sql.BigInt, Number(req.body.ve_cu_id))
      .input('chuyen_tau_moi_id', sql.BigInt, Number(req.body.chuyen_tau_moi_id))
      .input('cho_ngoi_moi_id', sql.BigInt, Number(req.body.cho_ngoi_moi_id))
      .input('ga_di_moi_id', sql.BigInt, Number(req.body.ga_di_moi_id))
      .input('ga_den_moi_id', sql.BigInt, Number(req.body.ga_den_moi_id))
      .input('ly_do', sql.NVarChar(255), req.body.ly_do || null)
      .input('nhan_vien_duyet_id', sql.BigInt, Number(req.user.id))
      .input('ca_ban_ve_id', sql.BigInt, caBanVeId ? Number(caBanVeId) : null)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_doi_ve');

    return res.json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Đổi vé thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.checkinTicket = async (req, res) => {
  try {
    const { ve_id, ma_ve } = req.body;
    const pool = await getPool();
    const result = await pool.request()
      .input('ve_id', sql.BigInt, ve_id ? Number(ve_id) : null)
      .input('ma_ve', sql.VarChar(30), ma_ve ? String(ma_ve).trim() : null)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_soat_ve');

    return res.json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Soát vé thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.getShifts = async (req, res) => {
  try {
    const pool = await getPool();
    const trangThai = req.query.trang_thai ? String(req.query.trang_thai).trim().toUpperCase() : null;
    const onlyOwn = req.user.vai_tro === 'A03';

    const result = await pool.request()
      .input('nhan_vien_id', sql.BigInt, Number(req.user.id))
      .input('only_own', sql.Bit, onlyOwn ? 1 : 0)
      .input('trang_thai', sql.VarChar(20), trangThai || null)
      .query(`
        SELECT
          v.ca_ban_ve_id,
          c.nhan_vien_id,
          v.nhan_vien,
          c.ga_id,
          v.ma_ga,
          g.ten_ga,
          v.mo_ca_luc,
          v.dong_ca_luc,
          v.trang_thai,
          v.tien_dau_ca,
          v.thu_tien_mat,
          v.thu_khac_khong_vao_ket,
          v.tien_hoan,
          v.tien_chenh_lech_doi,
          v.tien_mat_du_kien,
          v.tien_kiem_dem,
          v.chenh_lech
        FROM dbo.vw_doi_soat_ca AS v
        INNER JOIN dbo.ca_ban_ve AS c ON c.id = v.ca_ban_ve_id
        INNER JOIN dbo.ga_tau    AS g ON g.id = c.ga_id
        WHERE (@only_own = 0 OR c.nhan_vien_id = @nhan_vien_id)
          AND (@trang_thai IS NULL OR v.trang_thai = @trang_thai)
        ORDER BY v.mo_ca_luc DESC, v.ca_ban_ve_id DESC
      `);

    return res.json({
      success: true,
      data: result.recordset,
      error_code: null,
      message: 'OK'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.openShift = async (req, res) => {
  try {
    const nhanVienId =
      req.user.vai_tro === 'A01' && req.body.nhan_vien_id
        ? Number(req.body.nhan_vien_id)
        : Number(req.user.id);
    const gaId = req.body.ga_id ? Number(req.body.ga_id) : (req.user.ga_cong_tac_id ? Number(req.user.ga_cong_tac_id) : null);
    const tienDauCa = req.body.tien_dau_ca !== undefined && req.body.tien_dau_ca !== null ? Number(req.body.tien_dau_ca) : 0;

    const pool = await getPool();
    const result = await pool.request()
      .input('nhan_vien_id', sql.BigInt, nhanVienId)
      .input('ga_id', sql.BigInt, gaId)
      .input('tien_dau_ca', sql.Decimal(18, 0), tienDauCa)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_mo_ca');

    return res.status(201).json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Mở ca bán vé thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.closeShift = async (req, res) => {
  try {
    const caBanVeId = req.body.ca_ban_ve_id ?? req.body.ca_id;
    const tienKiemDem = req.body.tien_kiem_dem;

    if (!caBanVeId) {
      return res.status(400).json({
        success: false,
        data: null,
        code: 'ERR_DU_LIEU_DAU_VAO',
        error_code: 'ERR_DU_LIEU_DAU_VAO',
        message: 'Phải cung cấp ca_ban_ve_id cần đóng.',
        sqlErrorNumber: null
      });
    }

    const pool = await getPool();

    // Chống IDOR: nhân viên A03 chỉ được đóng ca của chính mình
    if (req.user.vai_tro === 'A03') {
      const shiftCheck = await pool.request()
        .input('ca_ban_ve_id', sql.BigInt, Number(caBanVeId))
        .query(`SELECT id, nhan_vien_id FROM dbo.ca_ban_ve WHERE id = @ca_ban_ve_id`);

      const shiftRow = shiftCheck.recordset[0];
      if (shiftRow && Number(shiftRow.nhan_vien_id) !== Number(req.user.id)) {
        return res.status(403).json({
          success: false,
          data: null,
          code: 'ERR_FORBIDDEN',
          error_code: 'ERR_FORBIDDEN',
          message: 'Bạn không có quyền đóng ca bán vé của nhân viên khác.',
          sqlErrorNumber: null
        });
      }
    }

    const result = await pool.request()
      .input('ca_ban_ve_id', sql.BigInt, Number(caBanVeId))
      .input('tien_kiem_dem', sql.Decimal(18, 0), Number(tienKiemDem))
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_dong_ca');

    return res.json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Đóng và đối soát ca thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.releaseExpiredHolds = async (req, res) => {
  try {
    const batchSize = req.body?.batch_size ? Number(req.body.batch_size) : 200;
    const pool = await getPool();
    const result = await pool.request()
      .input('batch_size', sql.Int, batchSize)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_giai_phong_het_han');

    return res.json({
      success: true,
      data: result.recordset[0] || null,
      error_code: null,
      message: 'Giải phóng đơn giữ chỗ quá hạn thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.getReports = async (req, res) => {
  try {
    const chuyenTauId = req.query.chuyen_tau_id ? Number(req.query.chuyen_tau_id) : null;
    const pool = await getPool();

    const [dailyRev, trainRev, occupancy, shifts] = await Promise.all([
      pool.request().query(`
        SELECT ngay, so_giao_dich, thu_online, thu_tai_quay, tong_thu, tong_hoan, tong_phi_phat, doanh_thu_thuan
        FROM dbo.vw_doanh_thu_theo_ngay
        ORDER BY ngay DESC
      `),
      pool.request().query(`
        SELECT chuyen_tau_id, mac_tau, ma_tuyen, ngay_khoi_hanh, trang_thai_chuyen,
               tong_ve, ve_giu_cho, ve_da_ban, ve_da_soat, ve_huy_doi_het_han, doanh_thu_ve
        FROM dbo.vw_doanh_thu_theo_chuyen
        WHERE tong_ve > 0 OR trang_thai_chuyen = 'MO_BAN'
        ORDER BY doanh_thu_ve DESC, chuyen_tau_id ASC
      `),
      pool.request()
        .input('chuyen_tau_id', sql.BigInt, chuyenTauId)
        .query(`
          SELECT chuyen_tau_id, mac_tau, ngay_khoi_hanh, thu_tu_doan,
                 ma_ga_dau_doan, ma_ga_cuoi_doan, so_km_doan,
                 tong_cho, cho_da_khoa, cho_con_trong, ty_le_lap_day
          FROM dbo.vw_lap_day_theo_doan
          WHERE (@chuyen_tau_id IS NULL AND chuyen_tau_id = (SELECT TOP (1) id FROM dbo.chuyen_tau WHERE mac_tau = 'SE1' ORDER BY id ASC))
             OR (chuyen_tau_id = @chuyen_tau_id)
          ORDER BY chuyen_tau_id ASC, thu_tu_doan ASC
        `),
      pool.request().query(`
        SELECT TOP (50)
          ca_ban_ve_id, nhan_vien, ma_ga, mo_ca_luc, dong_ca_luc, trang_thai,
          tien_dau_ca, thu_tien_mat, thu_khac_khong_vao_ket, tien_hoan,
          tien_chenh_lech_doi, tien_mat_du_kien, tien_kiem_dem, chenh_lech
        FROM dbo.vw_doi_soat_ca
        ORDER BY mo_ca_luc DESC
      `)
    ]);

    const doanhThuNgay = dailyRev.recordset;
    const doanhThuChuyen = trainRev.recordset;
    const lapDayDoan = occupancy.recordset;
    const doiSoatCa = shifts.recordset;

    const tongThanhToan = doanhThuNgay.reduce((s, r) => s + Number(r.tong_thu || 0), 0);
    const tongHoanTra = doanhThuNgay.reduce((s, r) => s + Number(r.tong_hoan || 0), 0);
    const tongPhiPhat = doanhThuNgay.reduce((s, r) => s + Number(r.tong_phi_phat || 0), 0);
    const doanhThuRong = doanhThuNgay.reduce((s, r) => s + Number(r.doanh_thu_thuan || 0), 0);
    const tongVeHieuLuc = doanhThuChuyen.reduce((s, r) => s + Number(r.ve_da_ban || 0), 0);

    const summary = {
      tong_thanh_toan: tongThanhToan,
      tong_hoan_tra: tongHoanTra,
      tong_phi_phat: tongPhiPhat,
      doanh_thu_rong: doanhThuRong,
      tong_ve_hieu_luc: tongVeHieuLuc
    };

    // Chuẩn hóa sẵn cho DashboardPage (tránh undefined / NaN)
    const segmentStats = lapDayDoan.map((r) => ({
      chuyen_tau_id: r.chuyen_tau_id,
      mac_tau: r.mac_tau,
      thu_tu_doan: r.thu_tu_doan,
      ma_ga_dau_doan: r.ma_ga_dau_doan,
      ma_ga_cuoi_doan: r.ma_ga_cuoi_doan,
      chang: `${r.ma_ga_dau_doan} → ${r.ma_ga_cuoi_doan}`,
      so_km_doan: Number(r.so_km_doan || 0),
      so_cho_da_giu_ban: Number(r.cho_da_khoa || 0),
      cho_da_khoa: Number(r.cho_da_khoa || 0),
      cho_con_trong: Number(r.cho_con_trong || 0),
      tong_cho: Number(r.tong_cho || 0),
      ty_le_lap_day: Number(r.ty_le_lap_day || 0)
    }));

    const byTrain = doanhThuChuyen.map((r) => ({
      trip_id: r.chuyen_tau_id,
      chuyen_tau_id: r.chuyen_tau_id,
      mac_tau: r.mac_tau,
      ma_tuyen: r.ma_tuyen,
      ten_tuyen: r.ma_tuyen,
      ngay_khoi_hanh: r.ngay_khoi_hanh,
      trang_thai_chuyen: r.trang_thai_chuyen,
      so_ve_hieu_luc: Number(r.ve_da_ban || 0),
      ve_da_ban: Number(r.ve_da_ban || 0),
      ve_da_soat: Number(r.ve_da_soat || 0),
      doanh_thu: Number(r.doanh_thu_ve || 0),
      doanh_thu_ve: Number(r.doanh_thu_ve || 0)
    }));

    const trips = doanhThuChuyen.map((r) => ({
      id: Number(r.chuyen_tau_id),
      mac_tau: r.mac_tau,
      ten_tuyen: r.ma_tuyen
    }));

    return res.json({
      success: true,
      data: {
        summary,
        doanh_thu_theo_ngay: doanhThuNgay,
        doanh_thu_theo_chuyen: doanhThuChuyen,
        lap_day_doan: lapDayDoan,
        doi_soat_ca: doiSoatCa,
        segmentStats,
        byTrain,
        trips
      },
      error_code: null,
      message: 'OK'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};
