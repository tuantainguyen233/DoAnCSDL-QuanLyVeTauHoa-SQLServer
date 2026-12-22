const { sql, getPool } = require('../config/db');
const { sendSqlError } = require('../services/sqlErrorMapper');

exports.createHold = async (req, res) => {
  try {
    const {
      chuyen_tau_id,
      ga_di_id,
      ga_den_id,
      ho_ten_nguoi_dat,
      sdt_lien_he,
      email,
      kenh_ban,
      ca_ban_ve_id,
      hanh_khach_json,
      danh_sach_ve_json,
      ttl_phut
    } = req.body;

    const resolvedKenhBan = kenh_ban || (req.user.vai_tro === 'A03' ? 'TAI_QUAY' : 'ONLINE');
    // Ràng buộc ck_ddv_kenh_nguon: ONLINE bắt buộc nguoi_dat_id NOT NULL; TAI_QUAY bắt buộc ca_ban_ve_id NOT NULL
    const resolvedNguoiDatId =
      resolvedKenhBan === 'ONLINE' ? Number(req.user.id) : (req.body.nguoi_dat_id ? Number(req.body.nguoi_dat_id) : null);
    const resolvedCaId =
      resolvedKenhBan === 'TAI_QUAY' ? (ca_ban_ve_id ? Number(ca_ban_ve_id) : null) : null;

    const rawPassengers = hanh_khach_json !== undefined ? hanh_khach_json : danh_sach_ve_json;
    const hanhKhachStr = typeof rawPassengers === 'string' ? rawPassengers : JSON.stringify(rawPassengers || []);

    const pool = await getPool();
    const result = await pool.request()
      .input('chuyen_tau_id', sql.BigInt, Number(chuyen_tau_id))
      .input('ga_di_id', sql.BigInt, Number(ga_di_id))
      .input('ga_den_id', sql.BigInt, Number(ga_den_id))
      .input('kenh_ban', sql.VarChar(20), resolvedKenhBan)
      .input('nguoi_dat_id', sql.BigInt, resolvedNguoiDatId)
      .input('ca_ban_ve_id', sql.BigInt, resolvedCaId)
      .input('ho_ten_nguoi_dat', sql.NVarChar(100), ho_ten_nguoi_dat)
      .input('sdt_lien_he', sql.VarChar(15), sdt_lien_he)
      .input('email', sql.NVarChar(150), email || null)
      .input('hanh_khach_json', sql.NVarChar(sql.MAX), hanhKhachStr)
      .input('ttl_phut', sql.Int, ttl_phut ? Number(ttl_phut) : 10)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_tao_giu_cho');

    const order = result.recordsets?.[0]?.[0] || null;
    const tickets = result.recordsets?.[1] || [];

    return res.status(201).json({
      success: true,
      data: { order, tickets },
      error_code: null,
      message: 'Giữ chỗ thành công trong 10 phút.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.confirmPayment = async (req, res) => {
  try {
    const donDatVeId = req.body.don_dat_ve_id ?? req.body.don_id;
    const caBanVeId = req.body.ca_ban_ve_id ?? req.body.ca_id ?? null;
    const { phuong_thuc, so_tien } = req.body;
    const requestKey = req.headers['idempotency-key'] || req.body.request_key;

    if (!requestKey) {
      return res.status(400).json({
        success: false,
        data: null,
        code: 'ERR_DU_LIEU_DAU_VAO',
        error_code: 'ERR_DU_LIEU_DAU_VAO',
        message: 'Bắt buộc truyền Idempotency-Key hoặc request_key.',
        sqlErrorNumber: null
      });
    }

    if (!donDatVeId) {
      return res.status(400).json({
        success: false,
        data: null,
        code: 'ERR_DU_LIEU_DAU_VAO',
        error_code: 'ERR_DU_LIEU_DAU_VAO',
        message: 'Thiếu don_dat_ve_id cần thanh toán.',
        sqlErrorNumber: null
      });
    }

    const pool = await getPool();

    // Kiểm tra tồn tại & chống IDOR khi hành khách A04 thanh toán đơn của người khác
    const orderCheck = await pool.request()
      .input('don_dat_ve_id', sql.BigInt, Number(donDatVeId))
      .query(`SELECT id, nguoi_dat_id, tong_tien, kenh_ban FROM dbo.don_dat_ve WHERE id = @don_dat_ve_id`);

    const orderRow = orderCheck.recordset[0];
    if (!orderRow) {
      return res.status(404).json({
        success: false,
        data: null,
        code: 'ERR_KHONG_TIM_THAY',
        error_code: 'ERR_KHONG_TIM_THAY',
        message: 'Không tìm thấy đơn đặt vé theo don_dat_ve_id đã cung cấp.',
        sqlErrorNumber: 50008
      });
    }

    if (req.user.vai_tro === 'A04' && Number(orderRow.nguoi_dat_id) !== Number(req.user.id)) {
      return res.status(403).json({
        success: false,
        data: null,
        code: 'ERR_FORBIDDEN',
        error_code: 'ERR_FORBIDDEN',
        message: 'Bạn không có quyền thanh toán đơn đặt vé của người khác.',
        sqlErrorNumber: null
      });
    }

    const resolvedSoTien =
      so_tien !== undefined && so_tien !== null && so_tien !== ''
        ? Number(so_tien)
        : Number(orderRow.tong_tien);

    const result = await pool.request()
      .input('don_dat_ve_id', sql.BigInt, Number(donDatVeId))
      .input('phuong_thuc', sql.VarChar(30), phuong_thuc)
      .input('so_tien', sql.Decimal(18, 0), resolvedSoTien)
      .input('request_key', sql.VarChar(100), String(requestKey).trim())
      .input('ca_ban_ve_id', sql.BigInt, caBanVeId ? Number(caBanVeId) : null)
      .input('nguoi_thuc_hien_id', sql.BigInt, Number(req.user.id))
      .execute('dbo.sp_xac_nhan_thanh_toan');

    const payment = result.recordsets?.[0]?.[0] || null;
    const tickets = result.recordsets?.[1] || [];

    return res.json({
      success: true,
      data: { payment, tickets },
      error_code: null,
      message: payment?.da_xu_ly_truoc_do
        ? 'Giao dịch đã được xử lý trước đó (Idempotent).'
        : 'Thanh toán và xuất vé thành công.'
    });
  } catch (err) {
    return sendSqlError(res, err);
  }
};

exports.getMyOrders = async (req, res) => {
  try {
    const pool = await getPool();
    const maVe = req.query.ma_ve ? String(req.query.ma_ve).trim() : null;
    const sdtLienHe = req.query.sdt_lien_he ? String(req.query.sdt_lien_he).trim() : null;
    const isStaff = req.user.vai_tro === 'A01' || req.user.vai_tro === 'A03';

    const request = pool.request()
      .input('nguoi_dat_id', sql.BigInt, Number(req.user.id))
      .input('is_staff', sql.Bit, isStaff ? 1 : 0)
      .input('ma_ve', sql.VarChar(30), maVe || null)
      .input('sdt_lien_he', sql.VarChar(15), isStaff && sdtLienHe ? sdtLienHe : null);

    // A04 luôn bị khóa cứng d.nguoi_dat_id = @nguoi_dat_id (chống IDOR)
    // A01/A03 có thể tra cứu theo ma_ve / sdt_lien_he hoặc lấy 100 vé mới nhất
    const result = await request.query(`
      SELECT TOP (200)
        d.id                AS don_id,
        d.id                AS don_dat_ve_id,
        d.ma_don,
        d.nguoi_dat_id,
        d.ca_ban_ve_id,
        d.kenh_ban,
        d.ho_ten_nguoi_dat,
        d.sdt_lien_he,
        d.tong_tien,
        d.trang_thai        AS trang_thai_don,
        d.het_han_luc,
        d.tao_luc,
        v.id                AS ve_id,
        v.ma_ve,
        v.chuyen_tau_id,
        ct.mac_tau,
        ct.ngay_khoi_hanh,
        v.ga_di_id,
        gdi.ma_ga           AS ma_ga_di,
        gdi.ten_ga          AS ten_ga_di,
        v.ga_den_id,
        gden.ma_ga          AS ma_ga_den,
        gden.ten_ga         AS ten_ga_den,
        v.thu_tu_ga_di,
        v.thu_tu_ga_den,
        v.cho_ngoi_id,
        cn.so_cho,
        cn.so_khoang,
        cn.tang_giuong,
        tx.ma_toa,
        tx.ten_toa,
        hc.ma_hang,
        hc.ten_hang,
        v.doi_tuong_id,
        dt.ma_doi_tuong,
        dt.ten_doi_tuong,
        v.ho_ten_hk,
        v.loai_giay_to,
        v.so_giay_to,
        v.ngay_sinh_hk,
        v.gia_goc,
        v.so_tien_giam,
        v.gia_ve,
        v.trang_thai        AS trang_thai_ve,
        v.soat_ve_luc
      FROM dbo.don_dat_ve AS d
      INNER JOIN dbo.ve               AS v    ON v.don_dat_ve_id = d.id
      INNER JOIN dbo.chuyen_tau       AS ct   ON ct.id           = v.chuyen_tau_id
      INNER JOIN dbo.ga_tau           AS gdi  ON gdi.id          = v.ga_di_id
      INNER JOIN dbo.ga_tau           AS gden ON gden.id         = v.ga_den_id
      INNER JOIN dbo.doi_tuong_khach  AS dt   ON dt.id           = v.doi_tuong_id
      LEFT  JOIN dbo.cho_ngoi         AS cn   ON cn.id           = v.cho_ngoi_id
      LEFT  JOIN dbo.toa_xe           AS tx   ON tx.id           = cn.toa_xe_id
      LEFT  JOIN dbo.hang_cho         AS hc   ON hc.id           = tx.hang_cho_id
      WHERE (@is_staff = 1 OR d.nguoi_dat_id = @nguoi_dat_id)
        AND (@ma_ve IS NULL OR v.ma_ve LIKE '%' + @ma_ve + '%')
        AND (@sdt_lien_he IS NULL OR d.sdt_lien_he LIKE '%' + @sdt_lien_he + '%')
      ORDER BY d.tao_luc DESC, v.id ASC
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
