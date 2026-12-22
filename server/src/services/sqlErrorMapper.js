// Ánh xạ đầy đủ 15 mã lỗi chuẩn THROW (50001–50021) theo mục 5.2 docs/SQL_CONTRACT.md
const SQL_ERROR_MAP = {
  50001: { status: 409, code: 'ERR_GHE_DA_GIU', defaultMessage: 'Chỗ ngồi đã được giữ hoặc đã bán trên ít nhất một đoạn giao nhau.' },
  50002: { status: 409, code: 'ERR_HET_HAN_TTL', defaultMessage: 'Đơn đặt vé đã quá hạn giữ chỗ TTL và chỗ ngồi đã được giải phóng.' },
  50003: { status: 422, code: 'ERR_QUA_HAN_HOAN_4H', defaultMessage: 'Chỉ cho phép hoàn/đổi vé trước giờ tàu chạy tại ga đi ít nhất 4 giờ.' },
  50004: { status: 409, code: 'ERR_TRUNG_REQUEST_KEY', defaultMessage: 'request_key đã được sử dụng cho một đơn đặt vé khác.' },
  50005: { status: 409, code: 'ERR_VE_DA_SOAT', defaultMessage: 'Vé đã được soát lên tàu, không thể soát lại hoặc hoàn/đổi.' },
  50006: { status: 422, code: 'ERR_VI_PHAM_TRE_EM_BR09', defaultMessage: 'Vi phạm quy tắc trẻ em dưới 6 tuổi phải có người lớn đi kèm (BR09).' },
  50007: { status: 409, code: 'ERR_GHE_BAO_TRI', defaultMessage: 'Chỗ ngồi hoặc toa xe đang ở trạng thái bảo trì (BAO_TRI).' },
  50008: { status: 404, code: 'ERR_KHONG_TIM_THAY', defaultMessage: 'Không tìm thấy dữ liệu yêu cầu.' },
  50009: { status: 409, code: 'ERR_TRANG_THAI_KHONG_HOP_LE', defaultMessage: 'Trạng thái thực thể hiện tại không cho phép thực hiện nghiệp vụ này.' },
  50010: { status: 400, code: 'ERR_CHANG_KHONG_HOP_LE', defaultMessage: 'Cặp ga đi và ga đến không hợp lệ trên lịch trình chuyến tàu.' },
  50011: { status: 422, code: 'ERR_KHONG_CO_BANG_GIA', defaultMessage: 'Không tìm thấy phiên bản giá đang hoạt động cho tuyến, hạng chỗ và ngày khởi hành.' },
  50012: { status: 400, code: 'ERR_DU_LIEU_DAU_VAO', defaultMessage: 'Dữ liệu đầu vào không hợp lệ.' },
  50013: { status: 422, code: 'ERR_SO_TIEN_KHONG_KHOP', defaultMessage: 'Số tiền thanh toán không khớp với tổng tiền của đơn đặt vé.' },
  50020: { status: 409, code: 'ERR_CA_DA_MO', defaultMessage: 'Nhân viên hiện đã có một ca bán vé ở trạng thái DANG_MO.' },
  50021: { status: 422, code: 'ERR_CA_KHONG_HOP_LE', defaultMessage: 'Ca bán vé không hợp lệ: thiếu mã ca tại quầy, ca không tồn tại hoặc đã đóng.' }
};

function cleanSqlMessage(rawMessage, fallback) {
  if (!rawMessage) return fallback;
  // Bỏ tiền tố [ERR_CODE] nếu SP đã gắn sẵn để thông báo gọn gàng cho UI
  return String(rawMessage).replace(/^\[[A-Z0-9_]+\]\s*/, '').trim() || fallback;
}

function mapSqlError(err) {
  const sqlErrorNumber = err?.number || err?.originalError?.info?.number || null;
  const rawMessage = err?.message || '';

  // 1. Ưu tiên ánh xạ trực tiếp theo err.number trong dải chuẩn 50001–50021
  if (sqlErrorNumber && SQL_ERROR_MAP[sqlErrorNumber]) {
    const entry = SQL_ERROR_MAP[sqlErrorNumber];
    return {
      status: entry.status,
      code: entry.code,
      message: cleanSqlMessage(rawMessage, entry.defaultMessage),
      sqlErrorNumber
    };
  }

  // 2. Bắt lỗi trigger nghiệp vụ 51002 / 51004
  if (sqlErrorNumber === 51002 || sqlErrorNumber === 51004) {
    return {
      status: 409,
      code: sqlErrorNumber === 51002 ? 'ERR_LICH_TRINH_DA_KHOA' : 'ERR_TRUNG_PHIEN_BAN_GIA',
      message: cleanSqlMessage(rawMessage, 'Vi phạm quy tắc toàn vẹn dữ liệu nghiệp vụ.'),
      sqlErrorNumber
    };
  }

  // 3. Vi phạm PK/Unique (2601 / 2627)
  if (sqlErrorNumber === 2627 || sqlErrorNumber === 2601) {
    if (rawMessage.includes('pk_giu_cho_doan')) {
      return { status: 409, code: 'ERR_GHE_DA_GIU', message: 'Chỗ ngồi trên chặng này đã có người giữ hoặc đặt.', sqlErrorNumber };
    }
    if (rawMessage.includes('request_key') || rawMessage.includes('uq_tt_request_key')) {
      return { status: 409, code: 'ERR_TRUNG_REQUEST_KEY', message: 'Yêu cầu thanh toán này đã được xử lý trước đó.', sqlErrorNumber };
    }
    if (rawMessage.includes('uq_ca_ban_ve_dang_mo')) {
      return { status: 409, code: 'ERR_CA_DA_MO', message: 'Nhân viên hiện đang có một ca bán vé chưa đóng.', sqlErrorNumber };
    }
    return { status: 409, code: 'ERR_DUPLICATE_DATA', message: 'Dữ liệu bị trùng lặp ràng buộc duy nhất.', sqlErrorNumber };
  }

  // 4. Vi phạm CHECK / FOREIGN KEY (547)
  if (sqlErrorNumber === 547) {
    return {
      status: 400,
      code: 'ERR_DU_LIEU_DAU_VAO',
      message: 'Dữ liệu không thỏa mãn ràng buộc toàn vẹn (CHECK/FOREIGN KEY).',
      sqlErrorNumber
    };
  }

  // 5. Fallback theo mã [ERR_...] trong chuỗi thông báo
  for (const [num, entry] of Object.entries(SQL_ERROR_MAP)) {
    if (rawMessage.includes(entry.code)) {
      return {
        status: entry.status,
        code: entry.code,
        message: cleanSqlMessage(rawMessage, entry.defaultMessage),
        sqlErrorNumber: Number(num)
      };
    }
  }

  return {
    status: 500,
    code: 'ERR_INTERNAL_SERVER',
    message: rawMessage || 'Lỗi máy chủ hoặc cơ sở dữ liệu.',
    sqlErrorNumber
  };
}

function sendSqlError(res, err) {
  const mapped = mapSqlError(err);
  return res.status(mapped.status).json({
    success: false,
    data: null,
    code: mapped.code,
    error_code: mapped.code,
    message: mapped.message,
    sqlErrorNumber: mapped.sqlErrorNumber
  });
}

module.exports = { mapSqlError, sendSqlError, SQL_ERROR_MAP };
