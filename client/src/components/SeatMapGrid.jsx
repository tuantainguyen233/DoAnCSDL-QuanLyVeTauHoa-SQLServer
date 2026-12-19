import { Empty, Tag, Tooltip, Typography } from 'antd';
import { formatVnd } from '../utils/format';

const { Text } = Typography;

const STATUS_CLASS_MAP = {
  TRONG: 'seat-trong',
  GIU_CHO: 'seat-giu-cho',
  DA_BAN: 'seat-da-ban',
  BAO_TRI: 'seat-bao-tri'
};

const STATUS_LABEL_MAP = {
  TRONG: 'Trống',
  GIU_CHO: 'Đang giữ (10p)',
  DA_BAN: 'Đã bán',
  BAO_TRI: 'Bảo trì'
};

export default function SeatMapGrid({ coach, selectedSeatIds = [], onToggleSeat }) {
  if (!coach) {
    return <Empty description="Chọn toa xe để xem sơ đồ chỗ ngồi" />;
  }

  const seats = coach.seats || [];
  const hasCompartments = seats.some((s) => s.so_khoang !== null && s.so_khoang !== undefined);

  const renderSeatButton = (seat) => {
    const isSelected = selectedSeatIds.includes(seat.id);
    const isDisabled = seat.tinh_trang !== 'TRONG';
    const cssClass = isSelected ? 'seat-dang-chon' : STATUS_CLASS_MAP[seat.tinh_trang] || 'seat-trong';
    const title = [
      `Chỗ ${seat.so_cho}`,
      seat.tang_giuong ? `Tầng ${seat.tang_giuong} (x${seat.he_so_tang})` : 'Ghế ngồi (x1.0)',
      `Trạng thái: ${isSelected ? 'Đang chọn' : STATUS_LABEL_MAP[seat.tinh_trang]}`,
      seat.gia_du_kien ? `Giá gốc người lớn: ${formatVnd(seat.gia_du_kien)}` : ''
    ]
      .filter(Boolean)
      .join(' | ');

    return (
      <Tooltip key={seat.id} title={title}>
        <button
          type="button"
          className={`seat-btn ${cssClass}`}
          disabled={isDisabled}
          onClick={() => onToggleSeat(coach, seat)}
        >
          <span>{seat.so_cho}</span>
          {seat.tang_giuong && <span style={{ fontSize: 10, opacity: 0.85 }}>T{seat.tang_giuong}</span>}
        </button>
      </Tooltip>
    );
  };

  // Nhóm theo số khoang nếu là toa giường nằm (so_khoang !== null)
  const compartments = {};
  if (hasCompartments) {
    for (const s of seats) {
      if (!compartments[s.so_khoang]) compartments[s.so_khoang] = [];
      compartments[s.so_khoang].push(s);
    }
  }

  return (
    <div className="coach-shell">
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12, flexWrap: 'wrap', gap: 8 }}>
        <div>
          <Text strong style={{ fontSize: 15 }}>
            {coach.ten_toa}
          </Text>{' '}
          <Tag color="blue">{coach.ten_hang}</Tag>
        </div>
        <Text type="secondary">Đơn giá cơ sở: {formatVnd(coach.don_gia_km)}/km</Text>
      </div>

      <div className="seat-legend">
        <div className="seat-legend-item">
          <span className="seat-box-sample seat-trong" /> Trống
        </div>
        <div className="seat-legend-item">
          <span className="seat-box-sample seat-dang-chon" /> Đang chọn
        </div>
        <div className="seat-legend-item">
          <span className="seat-box-sample seat-giu-cho" /> Đang giữ chỗ (10p)
        </div>
        <div className="seat-legend-item">
          <span className="seat-box-sample seat-da-ban" /> Đã bán trên chặng giao
        </div>
        <div className="seat-legend-item">
          <span className="seat-box-sample seat-bao-tri" /> Bảo trì
        </div>
      </div>

      {!hasCompartments ? (
        <div className="flat-seat-grid">{seats.map(renderSeatButton)}</div>
      ) : (
        <div className="berth-compartment-grid">
          {Object.entries(compartments).map(([khoang, list]) => {
            const sorted = list.slice().sort((a, b) => a.tang_giuong - b.tang_giuong || a.id - b.id);
            return (
              <div key={khoang} className="berth-compartment">
                <div style={{ marginBottom: 8, fontWeight: 600, fontSize: 13 }}>Khoang {khoang}</div>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(2, 1fr)', gap: 6 }}>
                  {sorted.map(renderSeatButton)}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
