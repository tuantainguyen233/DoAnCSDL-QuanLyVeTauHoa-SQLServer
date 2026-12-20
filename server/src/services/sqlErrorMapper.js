function mapSqlError(err) {
  const errorNumber = err.number || err.originalError?.info?.number;
  const message = err.message || '';

  // Vi phạm PK/Unique (ERR_GHE_DA_GIU hoặc trùng request_key / ca làm việc)
  if (errorNumber === 2627 || errorNumber === 2601) {
    if (message.includes('pk_giu_cho_doan')) {
      return { status: 409, code: 'ERR_GHE_DA_GIU', message: 'Chỗ ngồi trên chặng này đã có người giữ hoặc đặt.' };
    }
    if (message.includes('request_key')) {
      return { status: 409, code: 'ERR_TRUNG_REQUEST_KEY', message: 'Yêu cầu thanh toán này đã được xử lý trước đó.' };
    }
    if (message.includes('uq_ca_ban_ve_dang_mo')) {
      return { status: 409, code: 'ERR_CA_DANG_MO', message: 'Nhân viên hiện đang có một ca bán vé chưa đóng.' };
    }
    return { status: 409, code: 'ERR_DUPLICATE_DATA', message: 'Dữ liệu bị trùng lặp ràng buộc duy nhất.' };
  }

  // Mã lỗi THROW từ Stored Procedure (50001+)
  if (message.includes('ERR_HET_HAN_TTL')) {
    return { status: 400, code: 'ERR_HET_HAN_TTL', message: 'Đã quá thời hạn giữ chỗ 10 phút. Vui lòng đặt lại.' };
  }
  if (message.includes('ERR_QUA_HAN_HOAN_4H')) {
    return { status: 400, code: 'ERR_QUA_HAN_HOAN_4H', message: 'Không thể hoàn vé khi còn dưới 4 giờ trước giờ tàu rời ga.' };
  }
  if (message.includes('ERR_TRUNG_REQUEST_KEY')) {
    return { status: 409, code: 'ERR_TRUNG_REQUEST_KEY', message: 'Khóa Idempotency-Key đã tồn tại với nội dung khác.' };
  }

  return { status: 500, code: 'ERR_INTERNAL_SERVER', message: message || 'Lỗi máy chủ hoặc cơ sở dữ liệu.' };
}

module.exports = { mapSqlError };
