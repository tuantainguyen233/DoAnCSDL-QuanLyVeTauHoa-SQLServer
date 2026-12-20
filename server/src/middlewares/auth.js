const jwt = require('jsonwebtoken');

function authenticate(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({
      success: false,
      data: null,
      error_code: 'ERR_UNAUTHORIZED',
      message: 'Thiếu token xác thực Bearer.'
    });
  }

  const token = authHeader.split(' ')[1];
  try {
    req.user = jwt.verify(token, process.env.JWT_SECRET);
    next();
  } catch {
    return res.status(401).json({
      success: false,
      data: null,
      error_code: 'ERR_INVALID_TOKEN',
      message: 'Token không hợp lệ hoặc đã hết hạn.'
    });
  }
}

function authorize(...allowedRoles) {
  return (req, res, next) => {
    if (!req.user || !allowedRoles.includes(req.user.vai_tro)) {
      return res.status(403).json({
        success: false,
        data: null,
        error_code: 'ERR_FORBIDDEN',
        message: 'Bạn không có quyền thực hiện thao tác này.'
      });
    }
    next();
  };
}

module.exports = { authenticate, authorize };
