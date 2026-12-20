const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { sql, getPool } = require('../config/db');
const { mapSqlError } = require('../services/sqlErrorMapper');

exports.register = async (req, res) => {
  try {
    const { ten_dang_nhap, mat_khau, ho_ten, sdt, email } = req.body;
    const pool = await getPool();
    const hash = await bcrypt.hash(mat_khau, 10);

    const result = await pool.request()
      .input('ten_dang_nhap', sql.VarChar(50), ten_dang_nhap)
      .input('mat_khau_hash', sql.NVarChar(255), hash)
      .input('ho_ten', sql.NVarChar(100), ho_ten)
      .input('sdt', sql.VarChar(15), sdt || null)
      .input('email', sql.NVarChar(150), email || null)
      .query(`
        INSERT INTO dbo.nguoi_dung (ten_dang_nhap, mat_khau_hash, ho_ten, sdt, email, vai_tro)
        OUTPUT INSERTED.id, INSERTED.ten_dang_nhap, INSERTED.ho_ten, INSERTED.vai_tro
        VALUES (@ten_dang_nhap, @mat_khau_hash, @ho_ten, @sdt, @email, 'A04')
      `);

    return res.status(201).json({
      success: true,
      data: result.recordset[0],
      error_code: null,
      message: 'Đăng ký tài khoản hành khách thành công.'
    });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};

exports.login = async (req, res) => {
  try {
    const { ten_dang_nhap, mat_khau } = req.body;
    const pool = await getPool();

    const result = await pool.request()
      .input('ten_dang_nhap', sql.VarChar(50), ten_dang_nhap)
      .query(`
        SELECT id, ten_dang_nhap, mat_khau_hash, ho_ten, vai_tro, ga_cong_tac_id, trang_thai
        FROM dbo.nguoi_dung
        WHERE ten_dang_nhap = @ten_dang_nhap
      `);

    const user = result.recordset[0];
    if (!user || user.trang_thai !== 'HOAT_DONG') {
      return res.status(401).json({ success: false, data: null, error_code: 'ERR_LOGIN_FAILED', message: 'Tài khoản không tồn tại hoặc đã bị khóa.' });
    }

    const isMatch = await bcrypt.compare(mat_khau, user.mat_khau_hash);
    if (!isMatch) {
      return res.status(401).json({ success: false, data: null, error_code: 'ERR_LOGIN_FAILED', message: 'Sai mật khẩu.' });
    }

    const token = jwt.sign(
      { id: user.id, ten_dang_nhap: user.ten_dang_nhap, vai_tro: user.vai_tro, ga_cong_tac_id: user.ga_cong_tac_id },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRES_IN || '1d' }
    );

    return res.json({
      success: true,
      data: {
        token,
        user: { id: user.id, ten_dang_nhap: user.ten_dang_nhap, ho_ten: user.ho_ten, vai_tro: user.vai_tro }
      },
      error_code: null,
      message: 'Đăng nhập thành công.'
    });
  } catch (err) {
    const mapped = mapSqlError(err);
    return res.status(mapped.status).json({ success: false, data: null, error_code: mapped.code, message: mapped.message });
  }
};
