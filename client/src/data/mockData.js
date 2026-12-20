// Dữ liệu mô phỏng đồng bộ 100% với database/00_shared_dev_setup.sql (20 bảng 3NF - Nhóm 10)

export const STATIONS = [
  { id: 1, ma_ga: 'HN', ten_ga: 'Ga Hà Nội', tinh: 'TP. Hà Nội', km_mac_dinh: 0 },
  { id: 2, ma_ga: 'ND', ten_ga: 'Ga Nam Định', tinh: 'Tỉnh Ninh Bình', km_mac_dinh: 87 },
  { id: 3, ma_ga: 'TH', ten_ga: 'Ga Thanh Hóa', tinh: 'Tỉnh Thanh Hóa', km_mac_dinh: 175 },
  { id: 4, ma_ga: 'VI', ten_ga: 'Ga Vinh', tinh: 'Tỉnh Nghệ An', km_mac_dinh: 319 },
  { id: 5, ma_ga: 'DH', ten_ga: 'Ga Đồng Hới', tinh: 'Tỉnh Quảng Trị', km_mac_dinh: 522 },
  { id: 6, ma_ga: 'HU', ten_ga: 'Ga Huế', tinh: 'TP. Huế', km_mac_dinh: 688 },
  { id: 7, ma_ga: 'DN', ten_ga: 'Ga Đà Nẵng', tinh: 'TP. Đà Nẵng', km_mac_dinh: 791 },
  { id: 8, ma_ga: 'DT', ten_ga: 'Ga Diêu Trì', tinh: 'Tỉnh Gia Lai', km_mac_dinh: 1096 },
  { id: 9, ma_ga: 'NT', ten_ga: 'Ga Nha Trang', tinh: 'Tỉnh Khánh Hòa', km_mac_dinh: 1315 },
  { id: 10, ma_ga: 'SG', ten_ga: 'Ga Sài Gòn', tinh: 'TP. Hồ Chí Minh', km_mac_dinh: 1726 }
];

// Lộ trình BN_NAM (10 ga: HN -> SG)
const ROUTE_BN_NAM = [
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

// Lộ trình BN_BAC (10 ga: SG -> HN, km & phút tăng dần từ SG)
const ROUTE_BN_BAC = [
  { thu_tu_dung: 1, ga_id: 10, km_tich_luy: 0, phut_tu_ga_dau: 0 },
  { thu_tu_dung: 2, ga_id: 9, km_tich_luy: 411, phut_tu_ga_dau: 500 },
  { thu_tu_dung: 3, ga_id: 8, km_tich_luy: 630, phut_tu_ga_dau: 760 },
  { thu_tu_dung: 4, ga_id: 7, km_tich_luy: 935, phut_tu_ga_dau: 1120 },
  { thu_tu_dung: 5, ga_id: 6, km_tich_luy: 1038, phut_tu_ga_dau: 1270 },
  { thu_tu_dung: 6, ga_id: 5, km_tich_luy: 1204, phut_tu_ga_dau: 1455 },
  { thu_tu_dung: 7, ga_id: 4, km_tich_luy: 1407, phut_tu_ga_dau: 1680 },
  { thu_tu_dung: 8, ga_id: 3, km_tich_luy: 1551, phut_tu_ga_dau: 1825 },
  { thu_tu_dung: 9, ga_id: 2, km_tich_luy: 1639, phut_tu_ga_dau: 1930 },
  { thu_tu_dung: 10, ga_id: 1, km_tich_luy: 1726, phut_tu_ga_dau: 2040 }
];

// Tuyến Khu Đoạn HN_VI (4 ga: HN -> VI)
const ROUTE_HN_VI = ROUTE_BN_NAM.slice(0, 4);

export const DISCOUNT_GROUPS = [
  { id: 1, ma_doi_tuong: 'NGUOI_LON', ten_doi_tuong: 'Người lớn', ty_le_giam: 0, chiem_cho: true },
  { id: 2, ma_doi_tuong: 'SINH_VIEN', ten_doi_tuong: 'Sinh viên', ty_le_giam: 10, chiem_cho: true },
  { id: 3, ma_doi_tuong: 'NGUOI_CAO_TUOI', ten_doi_tuong: 'Người cao tuổi (từ 60)', ty_le_giam: 15, chiem_cho: true },
  { id: 4, ma_doi_tuong: 'TRE_EM_6_10', ten_doi_tuong: 'Trẻ em từ 6 đến 10 tuổi', ty_le_giam: 25, chiem_cho: true },
  { id: 5, ma_doi_tuong: 'TRE_EM_DUOI_6', ten_doi_tuong: 'Trẻ em dưới 6 tuổi', ty_le_giam: 100, chiem_cho: false },
  { id: 6, ma_doi_tuong: 'THUONG_BINH', ten_doi_tuong: 'Thương binh / Chính sách', ty_le_giam: 30, chiem_cho: true }
];

export const DOCUMENT_TYPES = [
  { value: 'CCCD', label: 'CCCD' },
  { value: 'HO_CHIEU', label: 'Hộ chiếu' },
  { value: 'THE_SV', label: 'Thẻ sinh viên' },
  { value: 'GIAY_KHAI_SINH', label: 'Giấy khai sinh' }
];

export const PAYMENT_METHODS = [
  { value: 'VIETQR', label: 'Thanh toán VietQR (Mô phỏng)' },
  { value: 'CHUYEN_KHOAN', label: 'Chuyển khoản ngân hàng' },
  { value: 'THE_NGAN_HANG', label: 'Thẻ ngân hàng' },
  { value: 'TIEN_MAT', label: 'Tiền mặt tại quầy ga (A03)' }
];

// Đúng đơn giá trong bảng phien_ban_gia của 00_shared_dev_setup.sql: NMDH 800, BnL 1100, AnL 1400
export const COACH_CLASSES = [
  { id: 1, ma_hang: 'NMDH', ten_hang: 'Ngồi mềm điều hòa', don_gia_km: 800 },
  { id: 2, ma_hang: 'BnL', ten_hang: 'Giường khoang 6 BnL', don_gia_km: 1100 },
  { id: 3, ma_hang: 'AnL', ten_hang: 'Giường khoang 4 VIP', don_gia_km: 1400 }
];

// Khớp 100% 18 chỗ ngồi mẫu của 3 toa trong dbo.cho_ngoi (00_shared_dev_setup.sql)
export const COACHES = [
  {
    id: 1,
    ma_toa: 'TOA-NMDH-01',
    ten_toa: 'Toa 1 - Ngồi mềm điều hòa',
    hang_cho_id: 1,
    so_thu_tu_toa: 1,
    seats: [
      { id: 1, toa_xe_id: 1, so_cho: '01', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 2, toa_xe_id: 1, so_cho: '02', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 3, toa_xe_id: 1, so_cho: '03', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 4, toa_xe_id: 1, so_cho: '04', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 5, toa_xe_id: 1, so_cho: '05', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 6, toa_xe_id: 1, so_cho: '06', so_khoang: null, tang_giuong: null, he_so_tang: 1.0, trang_thai: 'BAO_TRI' }
    ]
  },
  {
    id: 2,
    ma_toa: 'TOA-BnL-01',
    ten_toa: 'Toa 2 - Giường khoang 6',
    hang_cho_id: 2,
    so_thu_tu_toa: 2,
    seats: [
      { id: 7, toa_xe_id: 2, so_cho: '01', so_khoang: 1, tang_giuong: 1, he_so_tang: 1.15, trang_thai: 'HOAT_DONG' },
      { id: 8, toa_xe_id: 2, so_cho: '02', so_khoang: 1, tang_giuong: 1, he_so_tang: 1.15, trang_thai: 'HOAT_DONG' },
      { id: 9, toa_xe_id: 2, so_cho: '03', so_khoang: 1, tang_giuong: 2, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 10, toa_xe_id: 2, so_cho: '04', so_khoang: 1, tang_giuong: 2, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 11, toa_xe_id: 2, so_cho: '05', so_khoang: 1, tang_giuong: 3, he_so_tang: 0.9, trang_thai: 'HOAT_DONG' },
      { id: 12, toa_xe_id: 2, so_cho: '06', so_khoang: 1, tang_giuong: 3, he_so_tang: 0.9, trang_thai: 'HOAT_DONG' }
    ]
  },
  {
    id: 3,
    ma_toa: 'TOA-AnL-01',
    ten_toa: 'Toa 3 - Giường khoang 4 VIP',
    hang_cho_id: 3,
    so_thu_tu_toa: 3,
    seats: [
      { id: 13, toa_xe_id: 3, so_cho: '01', so_khoang: 1, tang_giuong: 1, he_so_tang: 1.1, trang_thai: 'HOAT_DONG' },
      { id: 14, toa_xe_id: 3, so_cho: '02', so_khoang: 1, tang_giuong: 1, he_so_tang: 1.1, trang_thai: 'HOAT_DONG' },
      { id: 15, toa_xe_id: 3, so_cho: '03', so_khoang: 1, tang_giuong: 2, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 16, toa_xe_id: 3, so_cho: '04', so_khoang: 1, tang_giuong: 2, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' },
      { id: 17, toa_xe_id: 3, so_cho: '05', so_khoang: 2, tang_giuong: 1, he_so_tang: 1.1, trang_thai: 'HOAT_DONG' },
      { id: 18, toa_xe_id: 3, so_cho: '06', so_khoang: 2, tang_giuong: 2, he_so_tang: 1.0, trang_thai: 'HOAT_DONG' }
    ]
  }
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

// Khởi hành +3, +4, +5 ngày lúc 19:30, 20:30, 21:50 giống phần B trong 00_shared_dev_setup.sql
const now = Date.now();
const dayMs = 24 * 3600 * 1000;
const isoAtHour = (offsetDays, hour, minute) => {
  const d = new Date(now + offsetDays * dayMs);
  d.setHours(hour, minute, 0, 0);
  return d.toISOString();
};

export const TRIPS = [
  {
    id: 1,
    mac_tau: 'SE1',
    ten_tuyen: 'Tuyến Bắc – Nam (Hà Nội → Sài Gòn)',
    gio_khoi_hanh: isoAtHour(3, 19, 30),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(3, 19, 30), ROUTE_BN_NAM),
    toa_ids: [1, 2, 3]
  },
  {
    id: 2,
    mac_tau: 'SE2',
    ten_tuyen: 'Tuyến Nam – Bắc (Sài Gòn → Hà Nội)',
    gio_khoi_hanh: isoAtHour(4, 20, 30),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(4, 20, 30), ROUTE_BN_BAC),
    toa_ids: [1, 2, 3]
  },
  {
    id: 3,
    mac_tau: 'NA1',
    ten_tuyen: 'Tuyến Khu Đoạn (Hà Nội → Vinh)',
    gio_khoi_hanh: isoAtHour(5, 21, 50),
    trang_thai: 'MO_BAN',
    lich_trinh_ga: buildSchedule(isoAtHour(5, 21, 50), ROUTE_HN_VI),
    toa_ids: [1, 2, 3]
  }
];

// Đúng 6 người dùng trong dbo.nguoi_dung của 00_shared_dev_setup.sql (mật khẩu demo: 123456)
export const MOCK_USERS = [
  { id: 1, ten_dang_nhap: 'admin_01', mat_khau_demo: '123456', ho_ten: 'Nguyễn Văn An', vai_tro: 'A01', vai_tro_ten: 'Quản trị viên hệ thống', sdt: '0901000001', email: 'admin@dsvn-demo.vn', ga_cong_tac_id: null, trang_thai: 'HOAT_DONG' },
  { id: 2, ten_dang_nhap: 'dieudo_01', mat_khau_demo: '123456', ho_ten: 'Trần Thị Bình', vai_tro: 'A02', vai_tro_ten: 'Nhân viên điều hành tàu', sdt: '0901000002', email: null, ga_cong_tac_id: null, trang_thai: 'HOAT_DONG' },
  { id: 3, ten_dang_nhap: 'nv_banve_hn', mat_khau_demo: '123456', ho_ten: 'Lê Minh Tuấn', vai_tro: 'A03', vai_tro_ten: 'Nhân viên bán & soát vé (Ga Hà Nội)', sdt: '0901000003', email: 'tuan.hn@dsvn-demo.vn', ga_cong_tac_id: 1, trang_thai: 'HOAT_DONG' },
  { id: 4, ten_dang_nhap: 'nv_banve_sg', mat_khau_demo: '123456', ho_ten: 'Phạm Ngọc Hân', vai_tro: 'A03', vai_tro_ten: 'Nhân viên bán & soát vé (Ga Sài Gòn)', sdt: '0901000004', email: 'han.sg@dsvn-demo.vn', ga_cong_tac_id: 10, trang_thai: 'HOAT_DONG' },
  { id: 5, ten_dang_nhap: 'khach_01', mat_khau_demo: '123456', ho_ten: 'Nguyễn Minh Đức', vai_tro: 'A04', vai_tro_ten: 'Hành khách', sdt: '0912345678', email: 'duc.sv@demo.edu.vn', ga_cong_tac_id: null, trang_thai: 'HOAT_DONG' },
  { id: 6, ten_dang_nhap: 'khach_02', mat_khau_demo: '123456', ho_ten: 'Hoàng Thị Mai Anh', vai_tro: 'A04', vai_tro_ten: 'Hành khách', sdt: '0987654321', email: 'maianh@demo.vn', ga_cong_tac_id: null, trang_thai: 'HOAT_DONG' }
];

// Tính giá gốc & giá thực thu đúng chuẩn BR08
export function calculateTicketPrice({ kmDi, kmDen, donGiaKm, heSoTang, tyLeGiam }) {
  const giaGoc = Math.round((kmDen - kmDi) * donGiaKm * heSoTang);
  const giaVe = Math.round((giaGoc * (1 - tyLeGiam / 100)) / 1000) * 1000;
  const soTienGiam = giaGoc - giaVe;
  return { giaGoc, giaVe, soTienGiam };
}

// Khớp 100% 07 đơn, 10 vé, 05 thanh toán, 01 hoàn vé và 34 dòng giu_cho_doan trong 00_shared_dev_setup.sql
const initialOrders = [
  {
    id: 1, ma_don: 'DDV-SE1-001', nguoi_dat_id: 5, ca_ban_ve_id: null,
    ho_ten_nguoi_dat: 'Nguyễn Minh Đức', sdt_lien_he: '0912345678', email: 'duc.sv@demo.edu.vn',
    kenh_ban: 'ONLINE', tong_tien: 901000, het_han_luc: new Date(now - 45 * 60000).toISOString(),
    trang_thai: 'DA_THANH_TOAN', tao_luc: new Date(now - 60 * 60000).toISOString(),
    request_key: 'REQ-SEED-001', phuong_thuc: 'CHUYEN_KHOAN'
  },
  {
    id: 2, ma_don: 'DDV-SE1-002', nguoi_dat_id: null, ca_ban_ve_id: 1,
    ho_ten_nguoi_dat: 'Trần Quốc Bảo', sdt_lien_he: '0911223344', email: 'bao.tran@demo.vn',
    kenh_ban: 'TAI_QUAY', tong_tien: 1183000, het_han_luc: new Date(now - 35 * 60000).toISOString(),
    trang_thai: 'DA_THANH_TOAN', tao_luc: new Date(now - 50 * 60000).toISOString(),
    request_key: 'REQ-SEED-002', phuong_thuc: 'TIEN_MAT'
  },
  {
    id: 3, ma_don: 'DDV-SE1-003', nguoi_dat_id: 6, ca_ban_ve_id: null,
    ho_ten_nguoi_dat: 'Hoàng Thị Mai Anh', sdt_lien_he: '0987654321', email: 'maianh@demo.vn',
    kenh_ban: 'ONLINE', tong_tien: 2658000, het_han_luc: new Date(now - 25 * 60000).toISOString(),
    trang_thai: 'DA_THANH_TOAN', tao_luc: new Date(now - 40 * 60000).toISOString(),
    request_key: 'REQ-SEED-003', phuong_thuc: 'VIETQR'
  },
  {
    id: 4, ma_don: 'DDV-NA1-004', nguoi_dat_id: null, ca_ban_ve_id: 1,
    ho_ten_nguoi_dat: 'Phạm Văn Hòa', sdt_lien_he: '0933445566', email: null,
    kenh_ban: 'TAI_QUAY', tong_tien: 217000, het_han_luc: new Date(now - 55 * 60000).toISOString(),
    trang_thai: 'DA_THANH_TOAN', tao_luc: new Date(now - 70 * 60000).toISOString(),
    request_key: 'REQ-SEED-004', phuong_thuc: 'TIEN_MAT'
  },
  {
    id: 5, ma_don: 'DDV-SE1-005', nguoi_dat_id: 5, ca_ban_ve_id: null,
    ho_ten_nguoi_dat: 'Đỗ Minh Quân', sdt_lien_he: '0944556677', email: 'quan.do@demo.vn',
    kenh_ban: 'ONLINE', tong_tien: 963000, het_han_luc: new Date(now + 10 * 60000).toISOString(),
    trang_thai: 'GIU_CHO', tao_luc: new Date(now - 5 * 60000).toISOString(),
    request_key: null, phuong_thuc: null
  },
  {
    id: 6, ma_don: 'DDV-SE2-006', nguoi_dat_id: 6, ca_ban_ve_id: null,
    ho_ten_nguoi_dat: 'Vũ Thu Trang', sdt_lien_he: '0955667788', email: 'trang.vu@demo.vn',
    kenh_ban: 'ONLINE', tong_tien: 1029000, het_han_luc: new Date(now - 15 * 60000).toISOString(),
    trang_thai: 'GIU_CHO', tao_luc: new Date(now - 30 * 60000).toISOString(),
    request_key: null, phuong_thuc: null
  },
  {
    id: 7, ma_don: 'DDV-SE2-007', nguoi_dat_id: null, ca_ban_ve_id: 1,
    ho_ten_nguoi_dat: 'Ngô Đức Thắng', sdt_lien_he: '0966778899', email: 'thang.ngo@demo.vn',
    kenh_ban: 'TAI_QUAY', tong_tien: 1691000, het_han_luc: new Date(now - 80 * 60000).toISOString(),
    trang_thai: 'DA_THANH_TOAN', tao_luc: new Date(now - 95 * 60000).toISOString(),
    request_key: 'REQ-SEED-007', phuong_thuc: 'THE_NGAN_HANG'
  }
];

const initialTickets = [
  {
    id: 1, ma_ve: 'VE-SE1-001', don_dat_ve_id: 1, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: 7, ten_toa: 'Toa 2 - Giường khoang 6', so_cho: '01',
    ga_di_id: 1, ga_den_id: 7, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Đà Nẵng',
    thu_tu_ga_di: 1, thu_tu_ga_den: 7, doi_tuong_id: 2, ten_doi_tuong: 'Sinh viên',
    ho_ten_hk: 'Nguyễn Minh Đức', loai_giay_to: 'THE_SV', so_giay_to: 'SV20250001', ngay_sinh_hk: '2005-05-15',
    gia_goc: 1000615, so_tien_giam: 99615, gia_ve: 901000, trang_thai: 'DA_XUAT', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 2, ma_ve: 'VE-SE1-002', don_dat_ve_id: 2, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: 7, ten_toa: 'Toa 2 - Giường khoang 6', so_cho: '01',
    ga_di_id: 7, ga_den_id: 10, ten_ga_di: 'Ga Đà Nẵng', ten_ga_den: 'Ga Sài Gòn',
    thu_tu_ga_di: 7, thu_tu_ga_den: 10, doi_tuong_id: 1, ten_doi_tuong: 'Người lớn',
    ho_ten_hk: 'Trần Quốc Bảo', loai_giay_to: 'CCCD', so_giay_to: '048092001234', ngay_sinh_hk: '1992-08-20',
    gia_goc: 1182775, so_tien_giam: 0, gia_ve: 1183000, trang_thai: 'DA_XUAT', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 3, ma_ve: 'VE-SE1-003', don_dat_ve_id: 3, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: 13, ten_toa: 'Toa 3 - Giường khoang 4 VIP', so_cho: '01',
    ga_di_id: 1, ga_den_id: 10, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Sài Gòn',
    thu_tu_ga_di: 1, thu_tu_ga_den: 10, doi_tuong_id: 1, ten_doi_tuong: 'Người lớn',
    ho_ten_hk: 'Hoàng Thị Mai Anh', loai_giay_to: 'CCCD', so_giay_to: '001194005678', ngay_sinh_hk: '1994-03-12',
    gia_goc: 2658040, so_tien_giam: 0, gia_ve: 2658000, trang_thai: 'DA_XUAT', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 4, ma_ve: 'VE-SE1-004', don_dat_ve_id: 3, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: null, ten_toa: 'Kèm người lớn', so_cho: 'MIỄN VÉ',
    ga_di_id: 1, ga_den_id: 10, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Sài Gòn',
    thu_tu_ga_di: 1, thu_tu_ga_den: 10, doi_tuong_id: 5, ten_doi_tuong: 'Trẻ em dưới 6 tuổi',
    ho_ten_hk: 'Hoàng Gia Bảo', loai_giay_to: 'GIAY_KHAI_SINH', so_giay_to: 'KS-2023-0088', ngay_sinh_hk: '2023-07-01',
    gia_goc: 0, so_tien_giam: 0, gia_ve: 0, trang_thai: 'DA_XUAT', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 5, ma_ve: 'VE-NA1-005', don_dat_ve_id: 4, chuyen_tau_id: 3, mac_tau: 'NA1',
    cho_ngoi_id: 1, ten_toa: 'Toa 1 - Ngồi mềm điều hòa', so_cho: '01',
    ga_di_id: 1, ga_den_id: 4, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Vinh',
    thu_tu_ga_di: 1, thu_tu_ga_den: 4, doi_tuong_id: 3, ten_doi_tuong: 'Người cao tuổi (từ 60)',
    ho_ten_hk: 'Phạm Văn Hòa', loai_giay_to: 'CCCD', so_giay_to: '038058009911', ngay_sinh_hk: '1958-11-05',
    gia_goc: 255200, so_tien_giam: 38200, gia_ve: 217000, trang_thai: 'DA_SOAT', da_doi_ve: false,
    soat_ve_luc: new Date(now - 30 * 60000).toISOString()
  },
  {
    id: 6, ma_ve: 'VE-SE1-006', don_dat_ve_id: 5, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: 2, ten_toa: 'Toa 1 - Ngồi mềm điều hòa', so_cho: '02',
    ga_di_id: 1, ga_den_id: 6, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Huế',
    thu_tu_ga_di: 1, thu_tu_ga_den: 6, doi_tuong_id: 1, ten_doi_tuong: 'Người lớn',
    ho_ten_hk: 'Đỗ Minh Quân', loai_giay_to: 'CCCD', so_giay_to: '001089004321', ngay_sinh_hk: '1989-02-14',
    gia_goc: 550400, so_tien_giam: 0, gia_ve: 550000, trang_thai: 'GIU_CHO', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 7, ma_ve: 'VE-SE1-007', don_dat_ve_id: 5, chuyen_tau_id: 1, mac_tau: 'SE1',
    cho_ngoi_id: 3, ten_toa: 'Toa 1 - Ngồi mềm điều hòa', so_cho: '03',
    ga_di_id: 1, ga_den_id: 6, ten_ga_di: 'Ga Hà Nội', ten_ga_den: 'Ga Huế',
    thu_tu_ga_di: 1, thu_tu_ga_den: 6, doi_tuong_id: 4, ten_doi_tuong: 'Trẻ em từ 6 đến 10 tuổi',
    ho_ten_hk: 'Đỗ Bảo Ngọc', loai_giay_to: 'GIAY_KHAI_SINH', so_giay_to: 'KS-2018-0192', ngay_sinh_hk: '2018-09-10',
    gia_goc: 550400, so_tien_giam: 137400, gia_ve: 413000, trang_thai: 'GIU_CHO', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 8, ma_ve: 'VE-SE2-008', don_dat_ve_id: 6, chuyen_tau_id: 2, mac_tau: 'SE2',
    cho_ngoi_id: 9, ten_toa: 'Toa 2 - Giường khoang 6', so_cho: '03',
    ga_di_id: 10, ga_den_id: 7, ten_ga_di: 'Ga Sài Gòn', ten_ga_den: 'Ga Đà Nẵng',
    thu_tu_ga_di: 1, thu_tu_ga_den: 4, doi_tuong_id: 1, ten_doi_tuong: 'Người lớn',
    ho_ten_hk: 'Vũ Thu Trang', loai_giay_to: 'CCCD', so_giay_to: '079195007788', ngay_sinh_hk: '1995-06-22',
    gia_goc: 1028500, so_tien_giam: 0, gia_ve: 1029000, trang_thai: 'GIU_CHO', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 9, ma_ve: 'VE-SE2-009', don_dat_ve_id: 6, chuyen_tau_id: 2, mac_tau: 'SE2',
    cho_ngoi_id: null, ten_toa: 'Kèm người lớn', so_cho: 'MIỄN VÉ',
    ga_di_id: 10, ga_den_id: 7, ten_ga_di: 'Ga Sài Gòn', ten_ga_den: 'Ga Đà Nẵng',
    thu_tu_ga_di: 1, thu_tu_ga_den: 4, doi_tuong_id: 5, ten_doi_tuong: 'Trẻ em dưới 6 tuổi',
    ho_ten_hk: 'Vũ Minh Khôi', loai_giay_to: 'GIAY_KHAI_SINH', so_giay_to: 'KS-2024-0311', ngay_sinh_hk: '2024-01-18',
    gia_goc: 0, so_tien_giam: 0, gia_ve: 0, trang_thai: 'GIU_CHO', da_doi_ve: false, soat_ve_luc: null
  },
  {
    id: 10, ma_ve: 'VE-SE2-010', don_dat_ve_id: 7, chuyen_tau_id: 2, mac_tau: 'SE2',
    cho_ngoi_id: 15, ten_toa: 'Toa 3 - Giường khoang 4 VIP', so_cho: '03',
    ga_di_id: 10, ga_den_id: 1, ten_ga_di: 'Ga Sài Gòn', ten_ga_den: 'Ga Hà Nội',
    thu_tu_ga_di: 1, thu_tu_ga_den: 10, doi_tuong_id: 6, ten_doi_tuong: 'Thương binh / Chính sách',
    ho_ten_hk: 'Ngô Đức Thắng', loai_giay_to: 'CCCD', so_giay_to: '030065003344', ngay_sinh_hk: '1965-04-30',
    gia_goc: 2416400, so_tien_giam: 725400, gia_ve: 1691000, trang_thai: 'DA_HUY', da_doi_ve: false, soat_ve_luc: null
  }
];

// Sinh đúng 34 dòng khóa đoạn giu_cho_doan theo đúng logic SQL (không gồm trẻ em < 6 & vé DA_HUY)
const initialLocks = [];
for (const tk of initialTickets) {
  if (tk.cho_ngoi_id !== null && ['GIU_CHO', 'DA_XUAT', 'DA_SOAT'].includes(tk.trang_thai)) {
    const order = initialOrders.find((o) => o.id === tk.don_dat_ve_id);
    for (let seg = tk.thu_tu_ga_di; seg < tk.thu_tu_ga_den; seg += 1) {
      initialLocks.push({
        chuyen_tau_id: tk.chuyen_tau_id,
        cho_ngoi_id: tk.cho_ngoi_id,
        thu_tu_doan: seg,
        ve_id: tk.id,
        trang_thai: tk.trang_thai,
        het_han_luc: tk.trang_thai === 'GIU_CHO' ? order.het_han_luc : null
      });
    }
  }
}

export const mockStore = {
  orders: [...initialOrders],
  tickets: [...initialTickets],
  locks: [...initialLocks],
  payments: [
    { id: 1, don_dat_ve_id: 1, ca_ban_ve_id: null, phuong_thuc: 'CHUYEN_KHOAN', so_tien: 901000, request_key: 'REQ-SEED-001', trang_thai: 'THANH_CONG' },
    { id: 2, don_dat_ve_id: 2, ca_ban_ve_id: 1, phuong_thuc: 'TIEN_MAT', so_tien: 1183000, request_key: 'REQ-SEED-002', trang_thai: 'THANH_CONG' },
    { id: 3, don_dat_ve_id: 3, ca_ban_ve_id: null, phuong_thuc: 'VIETQR', so_tien: 2658000, request_key: 'REQ-SEED-003', trang_thai: 'THANH_CONG' },
    { id: 4, don_dat_ve_id: 4, ca_ban_ve_id: 1, phuong_thuc: 'TIEN_MAT', so_tien: 217000, request_key: 'REQ-SEED-004', trang_thai: 'THANH_CONG' },
    { id: 5, don_dat_ve_id: 7, ca_ban_ve_id: 1, phuong_thuc: 'THE_NGAN_HANG', so_tien: 1691000, request_key: 'REQ-SEED-007', trang_thai: 'THANH_CONG' }
  ],
  refundsExchanges: [
    {
      id: 1,
      ve_cu_id: 10,
      ve_moi_id: null,
      nhan_vien_duyet_id: 3,
      ca_ban_ve_id: 1,
      loai_yeu_cau: 'HOAN_VE',
      ty_le_phi: 10,
      phi_phat: 169000,
      tien_hoan_tra: 1522000,
      tien_chenh_lech: 0,
      ly_do: 'Hành khách thay đổi lịch trình trước giờ tàu chạy > 24 giờ',
      thuc_hien_luc: new Date(now - 40 * 60000).toISOString()
    }
  ],
  shifts: [
    {
      id: 1,
      nhan_vien_id: 3,
      ten_nhan_vien: 'Lê Minh Tuấn – Quầy HN (A03)',
      ga_id: 1,
      ten_ga: 'Ga Hà Nội',
      mo_ca_luc: new Date(now - 2 * 3600000).toISOString(),
      dong_ca_luc: null,
      tien_dau_ca: 5000000,
      tien_thu_tien_mat: 1400000, // 1.183.000 (DDV-SE1-002) + 217.000 (DDV-NA1-004)
      tien_hoan_tien_mat: 1522000, // VE-SE2-010
      chenh_lech_doi_ve: 0,
      tien_kiem_dem: null,
      chenh_lech: null,
      trang_thai: 'DANG_MO'
    }
  ],
  nextOrderId: 8,
  nextTicketId: 11,
  nextPaymentId: 6,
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
