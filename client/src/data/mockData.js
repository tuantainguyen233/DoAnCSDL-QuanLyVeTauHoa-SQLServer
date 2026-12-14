// Dữ liệu mô phỏng chuẩn theo Đề cương Nhóm 10 (Tuyến Bắc – Nam 10 ga & Tuyến phụ Hà Nội – Vinh)

export const STATIONS = [
  { id: 1, ma_ga: 'HN', ten_ga: 'Ga Hà Nội', tinh: 'TP. Hà Nội', km_mac_dinh: 0 },
  { id: 2, ma_ga: 'ND', ten_ga: 'Ga Nam Định', tinh: 'Tỉnh Ninh Bình (Nam Định cũ)', km_mac_dinh: 87 },
  { id: 3, ma_ga: 'TH', ten_ga: 'Ga Thanh Hóa', tinh: 'Tỉnh Thanh Hóa', km_mac_dinh: 175 },
  { id: 4, ma_ga: 'VI', ten_ga: 'Ga Vinh', tinh: 'Tỉnh Nghệ An', km_mac_dinh: 319 },
  { id: 5, ma_ga: 'DH', ten_ga: 'Ga Đồng Hới', tinh: 'Tỉnh Quảng Trị (Quảng Bình cũ)', km_mac_dinh: 522 },
  { id: 6, ma_ga: 'HU', ten_ga: 'Ga Huế', tinh: 'TP. Huế', km_mac_dinh: 688 },
  { id: 7, ma_ga: 'DN', ten_ga: 'Ga Đà Nẵng', tinh: 'TP. Đà Nẵng', km_mac_dinh: 791 },
  { id: 8, ma_ga: 'DT', ten_ga: 'Ga Diêu Trì', tinh: 'Tỉnh Gia Lai (Bình Định cũ)', km_mac_dinh: 1096 },
  { id: 9, ma_ga: 'NT', ten_ga: 'Ga Nha Trang', tinh: 'Tỉnh Khánh Hòa', km_mac_dinh: 1315 },
  { id: 10, ma_ga: 'SG', ten_ga: 'Ga Sài Gòn', tinh: 'TP. Hồ Chí Minh', km_mac_dinh: 1726 }
];

// Lộ trình chuẩn 10 ga (HN -> SG: 9 đoạn cơ bản 1..9)
const ROUTE_HN_SG = [
  { thu_tu_dung: 1, ga_id: 1, km_tich_luy: 0, phut_tu_ga_dau: 0 },
  { thu_tu_dung: 2, ga_id: 2, km_tich_luy: 87, phut_tu_ga_dau: 110 },
  { thu_tu_dung: 3, ga_id: 3, km_tich_luy: 175, phut_tu_ga_dau: 215 },
  { thu_tu_dung: 4, ga_id: 4, km_tich_luy: 319, phut_tu_ga_dau: 360 },
  { thu_tu_dung: 5, ga_id: 5, km_tich_luy: 522, phut_tu_ga_dau: 585 },
  { thu_tu_dung: 6, ga_id: 6, km_tich_luy: 688, phut_tu_ga_dau: 770 },
  { thu_tu_dung: 7, ga_id: 7, km_tich_luy: 791, phut_tu_ga_dau: 920 },
  { thu_tu_dung: 8, ga_id: 8, km_tich_luy: 1096, phut_tu_ga_dau: 1280 },
  { thu_tu_dung: 9, ga_id: 9, km_tich_luy: 1315, phut_tu_ga_dau: 1540 },
  { thu_tu_dung: 10, ga_id: 10, km_tich_luy: 1726, phut_tu_ga_dau: 2040 }
];

// Lộ trình chiều ngược SG -> HN (10 ga, km tích lũy tăng dần từ 0..1726)
const ROUTE_SG_HN = [...ROUTE_HN_SG]
  .slice()
  .reverse()
  .map((stop, idx) => ({
    thu_tu_dung: idx + 1,
    ga_id: stop.ga_id,
    km_tich_luy: 1726 - stop.km_tich_luy,
    phut_tu_ga_dau: 2040 - stop.phut_tu_ga_dau
  }));

// Tuyến phụ ngắn 4 ga (HN -> VI) kiểm chứng N ga động
const ROUTE_HN_VI = ROUTE_HN_SG.slice(0, 4);

export const DISCOUNT_GROUPS = [
  { id: 1, ma_doi_tuong: 'NGUOI_LON', ten_doi_tuong: 'Người lớn', ty_le_giam: 0, chiem_cho: true },
  { id: 2, ma_doi_tuong: 'SINH_VIEN', ten_doi_tuong: 'Sinh viên', ty_le_giam: 10, chiem_cho: true },
  { id: 3, ma_doi_tuong: 'NGUOI_CAO_TUOI', ten_doi_tuong: 'Người cao tuổi (≥ 60)', ty_le_giam: 15, chiem_cho: true },
  { id: 4, ma_doi_tuong: 'TRE_EM_6_10', ten_doi_tuong: 'Trẻ em (6 đến < 10 tuổi)', ty_le_giam: 25, chiem_cho: true },
  { id: 5, ma_doi_tuong: 'TRE_EM_DUOI_6', ten_doi_tuong: 'Trẻ em (< 6 tuổi đi kèm)', ty_le_giam: 100, chiem_cho: false },
  { id: 6, ma_doi_tuong: 'THUONG_BINH', ten_doi_tuong: 'Thương binh / Người có công', ty_le_giam: 30, chiem_cho: true }
];

export const COACH_CLASSES = [
  { id: 1, ma_hang: 'NMDH', ten_hang: 'Ngồi mềm điều hòa', don_gia_km: 850 },
  { id: 2, ma_hang: 'BNL', ten_hang: 'Giường nằm khoang 6 điều hòa', don_gia_km: 1100 },
  { id: 3, ma_hang: 'ANL', ten_hang: 'Giường nằm khoang 4 VIP điều hòa', don_gia_km: 1350 }
];

function buildSeatsForCoach(toaId, maHang) {
  const seats = [];
  if (maHang === 'NMDH') {
    for (let i = 1; i <= 64; i += 1) {
      seats.push({
        id: toaId * 100 + i,
        toa_xe_id: toaId,
        so_cho: String(i).padStart(2, '0'),
        so_khoang: null,
        tang_giuong: null,
        he_so_tang: 1.0,
        trang_thai: i === 13 ? 'BAO_TRI' : 'HOAT_DONG'
      });
    }
    return seats;
  }

  if (maHang === 'BNL') {
    let idx = 1;
    for (let k = 1; k <= 7; k += 1) {
      for (let t = 1; t <= 3; t += 1) {
        const heSo = t === 1 ? 1.15 : t === 2 ? 1.0 : 0.9;
        for (let side = 1; side <= 2; side += 1) {
          seats.push({
            id: toaId * 100 + idx,
            toa_xe_id: toaId,
            so_cho: String(idx).padStart(2, '0'),
            so_khoang: k,
            tang_giuong: t,
            he_so_tang: heSo,
            trang_thai: 'HOAT_DONG'
          });
          idx += 1;
        }
      }
    }
    return seats;
  }

  let idx = 1;
  for (let k = 1; k <= 7; k += 1) {
    for (let t = 1; t <= 2; t += 1) {
      const heSo = t === 1 ? 1.1 : 1.0;
      for (let side = 1; side <= 2; side += 1) {
        seats.push({
          id: toaId * 100 + idx,
          toa_xe_id: toaId,
          so_cho: String(idx).padStart(2, '0'),
          so_khoang: k,
          tang_giuong: t,
          he_so_tang: heSo,
          trang_thai: 'HOAT_DONG'
        });
        idx += 1;
      }
    }
  }
  return seats;
}

export const COACHES = [
  { id: 1, ma_toa: 'NMDH-01', ten_toa: 'Toa 1 - Ngồi mềm ĐH', hang_cho_id: 1, so_thu_tu_toa: 1, seats: buildSeatsForCoach(1, 'NMDH') },
  { id: 2, ma_toa: 'BNL-02', ten_toa: 'Toa 2 - Khoang 6 ĐH', hang_cho_id: 2, so_thu_tu_toa: 2, seats: buildSeatsForCoach(2, 'BNL') },
  { id: 3, ma_toa: 'ANL-03', ten_toa: 'Toa 3 - Khoang 4 VIP', hang_cho_id: 3, so_thu_tu_toa: 3, seats: buildSeatsForCoach(3, 'ANL') }
];

function buildSchedule(baseIso, stops) {
  const startMs = new Date(baseIso).getTime();
  return stops.map((s, idx) => {
    const arriveMs = startMs + s.phut_tu_ga_dau * 60000;
    const departMs = arriveMs + (idx === 0 || idx === stops.length - 1 ? 0 : 5 * 60000);
    return {
      ...s,
      gio_den: idx === 0 ? null : new Date(arriveMs).toISOString(),
      gio_di: idx === stops.length - 1 ? null : new Date(departMs).toISOString()
    };
  });
}

// Tạo các chuyến tàu ở tương lai (hôm nay + 2 đến + 5 ngày) để luồng hoàn/đổi 24h/4h test được ngay
const now = Date.now();
const dayMs = 24 * 3600 * 1000;
const isoAtHour = (offsetDays, hour, minute) => {
  const d = new Date(now + offsetDays * dayMs);
  d.setHours(hour, minute, 0, 0);
  return d.toISOString();
};

export const TRIPS = [
  {
    id: 101,
    mac_tau: 'SE1',
    ten_tuyen: 'Hà Nội → Sài Gòn (Bắc – Nam)',
    gio_khoi_hanh: isoAtHour(2, 20, 55),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(2, 20, 55), ROUTE_HN_SG),
    toa_ids: [1, 2, 3]
  },
  {
    id: 102,
    mac_tau: 'SE3',
    ten_tuyen: 'Hà Nội → Sài Gòn (Bắc – Nam)',
    gio_khoi_hanh: isoAtHour(3, 19, 25),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(3, 19, 25), ROUTE_HN_SG),
    toa_ids: [1, 2, 3]
  },
  {
    id: 103,
    mac_tau: 'SE2',
    ten_tuyen: 'Sài Gòn → Hà Nội (Nam – Bắc)',
    gio_khoi_hanh: isoAtHour(2, 21, 50),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(2, 21, 50), ROUTE_SG_HN),
    toa_ids: [1, 2, 3]
  },
  {
    id: 104,
    mac_tau: 'SE5-PHU',
    ten_tuyen: 'Hà Nội → Vinh (Tuyến phụ 4 ga)',
    gio_khoi_hanh: isoAtHour(1, 8, 30),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(1, 8, 30), ROUTE_HN_VI),
    toa_ids: [1, 2]
  }
];

export const MOCK_USERS = [
  { id: 1, ten_dang_nhap: 'admin', ho_ten: 'Quản trị hệ thống (A01)', vai_tro: 'A01', sdt: '0901000001', email: 'admin@dsvn-demo.vn' },
  { id: 2, ten_dang_nhap: 'dieuhanh', ho_ten: 'Nhân viên điều hành (A02)', vai_tro: 'A02', sdt: '0901000002', email: 'ops@dsvn-demo.vn' },
  { id: 3, ten_dang_nhap: 'banve_hn', ho_ten: 'Nhân viên quầy Hà Nội (A03)', vai_tro: 'A03', sdt: '0901000003', email: 'counter@dsvn-demo.vn' },
  { id: 4, ten_dang_nhap: 'khachhang', ho_ten: 'Phạm Quang Tùng (A04)', vai_tro: 'A04', sdt: '0987654321', email: 'tungpq@utt.edu.vn' }
];

// Tính giá gốc & giá thực thu đúng chuẩn mục 3.3 của đề cương
export function calculateTicketPrice({ kmDi, kmDen, donGiaKm, heSoTang, tyLeGiam }) {
  const giaGoc = Math.round((kmDen - kmDi) * donGiaKm * heSoTang);
  const giaVe = Math.round((giaGoc * (1 - tyLeGiam / 100)) / 1000) * 1000;
  const soTienGiam = giaGoc - giaVe;
  return { giaGoc, giaVe, soTienGiam };
}

// Khởi tạo dữ liệu mẫu sẵn có (T03: Khách 1 đã mua Giường 12 Toa 2 tàu SE1 chặng HN (1) -> ĐN (7))
const initialOrders = [
  {
    id: 1,
    ma_don: 'DH-20261214-0001',
    nguoi_dat_id: 4,
    ho_ten_nguoi_dat: 'Phạm Quang Tùng',
    sdt_lien_he: '0987654321',
    email: 'tungpq@utt.edu.vn',
    kenh_ban: 'WEB',
    tong_tien: 901000,
    het_han_luc: null,
    trang_thai: 'DA_XUAT',
    tao_luc: new Date(now - 3600000).toISOString(),
    request_key: 'seed-req-0001',
    phuong_thuc: 'VIETQR'
  }
];

const initialTickets = [
  {
    id: 1,
    ma_ve: 'VE-SE1-000001',
    don_dat_ve_id: 1,
    chuyen_tau_id: 101,
    mac_tau: 'SE1',
    cho_ngoi_id: 212, // Toa 2 (BNL), Giường 12 (Tầng 1 hoặc tùy sơ đồ)
    ten_toa: 'Toa 2 - Khoang 6 ĐH',
    so_cho: '12',
    ga_di_id: 1,
    ga_den_id: 7,
    ten_ga_di: 'Ga Hà Nội',
    ten_ga_den: 'Ga Đà Nẵng',
    thu_tu_ga_di: 1,
    thu_tu_ga_den: 7,
    doi_tuong_id: 2,
    ten_doi_tuong: 'Sinh viên',
    ho_ten_hk: 'Nguyễn Văn An',
    loai_giay_to: 'CCCD',
    so_giay_to: '001204001234',
    gia_goc: 1000615,
    so_tien_giam: 99615,
    gia_ve: 901000,
    trang_thai: 'DA_XUAT',
    da_doi_ve: false,
    soat_ve_luc: null
  }
];

// Khóa đoạn cho Giường 12 Toa 2 Tàu SE1 trên các đoạn {1..6} (HN -> ĐN)
const initialLocks = [1, 2, 3, 4, 5, 6].map((seg) => ({
  chuyen_tau_id: 101,
  cho_ngoi_id: 212,
  thu_tu_doan: seg,
  ve_id: 1,
  trang_thai: 'DA_XUAT',
  het_han_luc: null
}));

export const mockStore = {
  orders: [...initialOrders],
  tickets: [...initialTickets],
  locks: [...initialLocks],
  refundsExchanges: [],
  shifts: [
    {
      id: 1,
      nhan_vien_id: 3,
      ten_nhan_vien: 'Nhân viên quầy Hà Nội (A03)',
      ga_id: 1,
      ten_ga: 'Ga Hà Nội',
      mo_ca_luc: new Date(now - 7200000).toISOString(),
      dong_ca_luc: null,
      tien_dau_ca: 2000000,
      tien_thu_tien_mat: 0,
      tien_hoan_tien_mat: 0,
      chenh_lech_doi_ve: 0,
      tien_kiem_dem: null,
      chenh_lech: null,
      trang_thai: 'DANG_MO'
    }
  ],
  nextOrderId: 2,
  nextTicketId: 2,
  nextShiftId: 2
};

export function cleanupExpiredMockHolds() {
  const nowMs = Date.now();
  const expiredOrderIds = new Set(
    mockStore.orders
      .filter((o) => o.trang_thai === 'GIU_CHO' && o.het_han_luc && new Date(o.het_han_luc).getTime() < nowMs)
      .map((o) => o.id)
  );
  if (expiredOrderIds.size === 0) return;

  mockStore.orders = mockStore.orders.map((o) =>
    expiredOrderIds.has(o.id) ? { ...o, trang_thai: 'HET_HAN' } : o
  );
  const expiredTicketIds = new Set();
  mockStore.tickets = mockStore.tickets.map((t) => {
    if (expiredOrderIds.has(t.don_dat_ve_id) && t.trang_thai === 'GIU_CHO') {
      expiredTicketIds.add(t.id);
      return { ...t, trang_thai: 'HET_HAN' };
    }
    return t;
  });
  mockStore.locks = mockStore.locks.filter((l) => !expiredTicketIds.has(l.ve_id));
}
