import axios from 'axios';
import {
  COACH_CLASSES,
  COACHES,
  DISCOUNT_GROUPS,
  DOCUMENT_TYPES,
  MOCK_USERS,
  PAYMENT_METHODS,
  STATIONS,
  TRIPS,
  calculateTicketPrice,
  cleanupExpiredMockHolds,
  mockStore
} from '../data/mockData';

const USE_MOCK = import.meta.env.VITE_USE_MOCK !== 'false';
const API_BASE_URL = import.meta.env.VITE_API_BASE_URL || 'http://localhost:5000/api';

const http = axios.create({
  baseURL: API_BASE_URL,
  timeout: 10000
});

http.interceptors.request.use((config) => {
  const token = localStorage.getItem('dsvn_token');
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

function ok(data, message = 'Thành công') {
  return { success: true, data, error_code: null, message };
}

function fail(errorCode, message, sqlErrorNumber = null) {
  return { success: false, data: null, code: errorCode, error_code: errorCode, message, sqlErrorNumber };
}

function extractApiError(err) {
  const payload = err?.response?.data;
  if (payload) {
    const code = payload.code || payload.error_code || 'ERR_API_ERROR';
    return {
      success: false,
      data: null,
      code,
      error_code: code,
      message: payload.message || 'Yêu cầu không thành công.',
      sqlErrorNumber: payload.sqlErrorNumber ?? null
    };
  }
  return fail('ERR_NETWORK', err?.message || 'Không thể kết nối tới Backend ExpressJS (http://localhost:5000)');
}

const delay = (ms = 180) => new Promise((resolve) => setTimeout(resolve, ms));

function hasCounterRole(role) {
  return !role || role === 'A03';
}

function minutesBeforeDeparture(trip, thuTuGaDi) {
  const stop = trip.lich_trinh_ga.find((s) => s.thu_tu_dung === thuTuGaDi);
  if (!stop || !stop.gio_di) return -1;
  return (new Date(stop.gio_di).getTime() - Date.now()) / 60000;
}

export const apiService = {
  isMockMode: () => USE_MOCK,

  // 1. POST /auth/login
  async login(payload) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/auth/login', payload);
        return data;
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    const user = MOCK_USERS.find((u) => u.ten_dang_nhap === payload.ten_dang_nhap?.trim());
    if (!user || (payload.mat_khau && payload.mat_khau !== user.mat_khau_demo)) {
      return fail('ERR_LOGIN_FAILED', 'Sai tên đăng nhập hoặc mật khẩu');
    }
    if (user.trang_thai === 'KHOA') {
      return fail('ERR_LOGIN_FAILED', 'Tài khoản này đã bị khóa (trang_thai = KHOA)');
    }
    const { mat_khau_demo: _hidden, ...safeUser } = user;
    return ok({ token: `mock-jwt-${user.vai_tro}-${user.id}`, user: safeUser }, 'Đăng nhập thành công');
  },

  // 2. POST /auth/register (authController.register trả user mới; tự login lấy JWT nếu backend chưa kèm token)
  async register(payload) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/auth/register', payload);
        if (data.success && !data.data?.token) {
          const loginRes = await this.login({
            ten_dang_nhap: payload.ten_dang_nhap,
            mat_khau: payload.mat_khau
          });
          if (loginRes.success) return loginRes;
        }
        return data;
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    const username = payload.ten_dang_nhap?.trim();
    const phone = payload.sdt?.trim() || null;
    const email = payload.email?.trim() || null;

    if (!username || !payload.mat_khau || !payload.ho_ten?.trim()) {
      return fail('ERR_VALIDATION', 'Vui lòng nhập đầy đủ tên đăng nhập, mật khẩu và họ tên');
    }
    if (phone && !/^0\d{9}$/.test(phone)) {
      return fail('ERR_INVALID_PHONE', 'Số điện thoại phải gồm đúng 10 chữ số bắt đầu bằng 0');
    }
    if (MOCK_USERS.some((u) => u.ten_dang_nhap === username)) {
      return fail('ERR_DUPLICATE_DATA', 'Tên đăng nhập đã tồn tại trong dbo.nguoi_dung');
    }
    if (phone && MOCK_USERS.some((u) => u.sdt === phone)) {
      return fail('ERR_DUPLICATE_DATA', 'Số điện thoại đã được sử dụng');
    }
    if (email && MOCK_USERS.some((u) => u.email === email)) {
      return fail('ERR_DUPLICATE_DATA', 'Email đã được sử dụng');
    }

    const newUser = {
      id: MOCK_USERS.length + 1,
      ten_dang_nhap: username,
      mat_khau_demo: payload.mat_khau,
      ho_ten: payload.ho_ten.trim(),
      vai_tro: 'A04',
      vai_tro_ten: 'Hành khách',
      sdt: phone,
      email,
      ga_cong_tac_id: null,
      trang_thai: 'HOAT_DONG'
    };
    MOCK_USERS.push(newUser);
    const { mat_khau_demo: _hidden, ...safeUser } = newUser;
    return ok({ token: `mock-jwt-A04-${newUser.id}`, user: safeUser }, 'Đăng ký tài khoản hành khách (A04) thành công');
  },

  // 3. GET /stations
  async getStations() {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get('/stations');
        if (!data.success) return data;
        const stations = Array.isArray(data.data) ? data.data : data.data?.stations || STATIONS;
        return ok({
          stations,
          discountGroups: DISCOUNT_GROUPS,
          documentTypes: DOCUMENT_TYPES,
          paymentMethods: PAYMENT_METHODS
        });
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay(100);
    return ok({
      stations: STATIONS,
      discountGroups: DISCOUNT_GROUPS,
      documentTypes: DOCUMENT_TYPES,
      paymentMethods: PAYMENT_METHODS
    });
  },

  // 4. GET /trips/search (tripController trả gio_roi_ga_di, gio_den_ga_den)
  async searchTrips({ ga_di_id, ga_den_id, ngay_di }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get('/trips/search', {
          params: { ga_di_id, ga_den_id, ngay_di }
        });
        if (!data.success) return data;
        const normalized = (data.data || []).map((row) => ({
          ...row,
          gio_di: row.gio_roi_ga_di || row.gio_di,
          gio_den: row.gio_den_ga_den || row.gio_den,
          ten_tuyen: row.ten_tuyen || `Chuyến ${row.mac_tau}`
        }));
        return ok(normalized);
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    cleanupExpiredMockHolds();
    const results = [];
    for (const trip of TRIPS) {
      const stopDi = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_di_id));
      const stopDen = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_den_id));
      if (!stopDi || !stopDen || stopDi.thu_tu_dung >= stopDen.thu_tu_dung) continue;
      if (ngay_di && ngay_di !== 'ALL' && stopDi.gio_di && !stopDi.gio_di.startsWith(ngay_di)) {
        continue;
      }
      const km = stopDen.km_tich_luy - stopDi.km_tich_luy;
      const lichTrinh = trip.lich_trinh_ga.map((s) => {
        const ga = STATIONS.find((st) => st.id === s.ga_id);
        return {
          ...s,
          ma_ga: ga?.ma_ga,
          ten_ga: ga?.ten_ga
        };
      });
      results.push({
        id: trip.id,
        mac_tau: trip.mac_tau,
        ten_tuyen: trip.ten_tuyen,
        trang_thai: trip.trang_thai,
        thu_tu_ga_di: stopDi.thu_tu_dung,
        thu_tu_ga_den: stopDen.thu_tu_dung,
        gio_den_ga_di: stopDi.gio_den,
        gio_di: stopDi.gio_di,
        gio_den: stopDen.gio_den,
        cu_ly_km: km,
        lich_trinh: lichTrinh,
        gia_thap_nhat: calculateTicketPrice({
          kmDi: stopDi.km_tich_luy,
          kmDen: stopDen.km_tich_luy,
          donGiaKm: 800,
          heSoTang: 1.0,
          tyLeGiam: 0
        }).giaVe
      });
    }
    return ok(results);
  },

  // 5. GET /trips/:id/seats (sp_tim_cho_trong trả bảng phẳng -> gom lại theo toa_xe_id cho SeatMapGrid)
  async getTripSeats(tripId, { ga_di_id, ga_den_id, tripMeta }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get(`/trips/${tripId}/seats`, {
          params: { ga_di_id, ga_den_id }
        });
        if (!data.success) return data;
        const rows = Array.isArray(data.data) ? data.data : [];
        const coachMap = new Map();
        for (const r of rows) {
          if (!coachMap.has(r.toa_xe_id)) {
            coachMap.set(r.toa_xe_id, {
              id: r.toa_xe_id,
              ma_toa: r.ma_toa,
              ten_toa: r.ten_toa,
              ma_hang: r.ma_hang,
              ten_hang: r.ten_hang,
              so_thu_tu_toa: r.so_thu_tu_toa,
              don_gia_km: r.so_km ? Math.round((r.gia_tam_tinh_nguoi_lon || 0) / (r.so_km * (r.he_so_tang || 1))) : 0,
              seats: []
            });
          }
          coachMap.get(r.toa_xe_id).seats.push({
            id: r.cho_ngoi_id,
            toa_xe_id: r.toa_xe_id,
            so_cho: r.so_cho,
            so_khoang: r.so_khoang,
            tang_giuong: r.tang_giuong,
            he_so_tang: Number(r.he_so_tang || 1),
            tinh_trang: r.trang_thai_cho === 'DA_GIU' ? 'GIU_CHO' : r.trang_thai_cho,
            gia_du_kien: Number(r.gia_tam_tinh_nguoi_lon || 0),
            so_km: r.so_km
          });
        }
        return ok({
          trip: {
            id: Number(tripId),
            mac_tau: tripMeta?.mac_tau || `Chuyến #${tripId}`,
            ten_tuyen: tripMeta?.ten_tuyen || '',
            gio_den_ga_di: tripMeta?.gio_den_ga_di || null,
            gio_di: tripMeta?.gio_di || null,
            gio_den: tripMeta?.gio_den || null,
            km_di: 0,
            km_den: rows[0]?.so_km || tripMeta?.cu_ly_km || 0
          },
          coaches: Array.from(coachMap.values())
        });
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    cleanupExpiredMockHolds();
    const trip = TRIPS.find((t) => t.id === Number(tripId));
    if (!trip) return fail('ERR_NOT_FOUND', 'Không tìm thấy chuyến tàu');
    const stopDi = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_di_id));
    const stopDen = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_den_id));
    if (!stopDi || !stopDen || stopDi.thu_tu_dung >= stopDen.thu_tu_dung) {
      return fail('ERR_INVALID_SEGMENT', 'Cặp ga đi/đến không hợp lệ trên chuyến tàu này');
    }

    const neededSegments = [];
    for (let seg = stopDi.thu_tu_dung; seg < stopDen.thu_tu_dung; seg += 1) {
      neededSegments.push(seg);
    }

    const coachesPayload = trip.toa_ids.map((toaId) => {
      const coach = COACHES.find((c) => c.id === toaId);
      const cls = COACH_CLASSES.find((cl) => cl.id === coach.hang_cho_id);
      const seats = coach.seats.map((seat) => {
        if (seat.trang_thai === 'BAO_TRI') {
          return { ...seat, tinh_trang: 'BAO_TRI', gia_du_kien: 0 };
        }
        const conflicts = mockStore.locks.filter(
          (l) =>
            l.chuyen_tau_id === trip.id &&
            l.cho_ngoi_id === seat.id &&
            neededSegments.includes(l.thu_tu_doan)
        );
        let tinhTrang = 'TRONG';
        if (conflicts.some((c) => c.trang_thai === 'DA_XUAT' || c.trang_thai === 'DA_SOAT')) {
          tinhTrang = 'DA_BAN';
        } else if (conflicts.length > 0) {
          tinhTrang = 'GIU_CHO';
        }
        const priceInfo = calculateTicketPrice({
          kmDi: stopDi.km_tich_luy,
          kmDen: stopDen.km_tich_luy,
          donGiaKm: cls.don_gia_km,
          heSoTang: seat.he_so_tang,
          tyLeGiam: 0
        });
        return {
          ...seat,
          tinh_trang: tinhTrang,
          gia_du_kien: priceInfo.giaVe,
          don_gia_km: cls.don_gia_km
        };
      });
      return {
        id: coach.id,
        ma_toa: coach.ma_toa,
        ten_toa: coach.ten_toa,
        ma_hang: cls.ma_hang,
        ten_hang: cls.ten_hang,
        don_gia_km: cls.don_gia_km,
        seats
      };
    });

    return ok({
      trip: {
        id: trip.id,
        mac_tau: trip.mac_tau,
        ten_tuyen: trip.ten_tuyen,
        gio_den_ga_di: stopDi.gio_den,
        gio_di: stopDi.gio_di,
        gio_den: stopDen.gio_den,
        km_di: stopDi.km_tich_luy,
        km_den: stopDen.km_tich_luy,
        thu_tu_ga_di: stopDi.thu_tu_dung,
        thu_tu_ga_den: stopDen.thu_tu_dung
      },
      coaches: coachesPayload
    });
  },

  // 6. POST /holds (bookingController dùng danh_sach_ve_json; sp_tao_giu_cho dùng hanh_khach_json)
  async createHold(payload) {
    if (!USE_MOCK) {
      try {
        const mappedItems = (payload.items || []).map((item) => ({
          cho_ngoi_id: item.cho_ngoi_id,
          doi_tuong_id: item.doi_tuong_id,
          ho_ten_hk: item.ho_ten_hk?.trim() || `Hành khách ${item.so_cho || 'đi kèm'}`,
          loai_giay_to: item.loai_giay_to || (Number(item.doi_tuong_id) === 5 ? 'GIAY_KHAI_SINH' : 'CCCD'),
          so_giay_to: item.so_giay_to || null,
          ngay_sinh_hk: item.ngay_sinh_hk || null
        }));
        const body = {
          chuyen_tau_id: payload.chuyen_tau_id,
          ga_di_id: payload.ga_di_id,
          ga_den_id: payload.ga_den_id,
          ho_ten_nguoi_dat: payload.ho_ten_nguoi_dat,
          sdt_lien_he: payload.sdt_lien_he,
          email: payload.email || null,
          kenh_ban: payload.kenh_ban || 'ONLINE',
          ca_ban_ve_id: payload.ca_ban_ve_id || null,
          hanh_khach_json: mappedItems
        };
        const { data } = await http.post('/holds', body);
        if (!data.success) return data;
        const rawOrder = data.data?.order || (Array.isArray(data.data) ? data.data[0] : data.data) || {};
        const rawTickets = Array.isArray(data.data?.tickets) ? data.data.tickets : [];
        const order = {
          id: Number(rawOrder.don_dat_ve_id || rawOrder.id),
          don_dat_ve_id: Number(rawOrder.don_dat_ve_id || rawOrder.id),
          ma_don: rawOrder.ma_don,
          ho_ten_nguoi_dat: payload.ho_ten_nguoi_dat,
          sdt_lien_he: payload.sdt_lien_he,
          kenh_ban: rawOrder.kenh_ban || payload.kenh_ban,
          ca_ban_ve_id: rawOrder.ca_ban_ve_id ?? payload.ca_ban_ve_id ?? null,
          tong_tien: Number(rawOrder.tong_tien || 0),
          het_han_luc: rawOrder.het_han_luc,
          trang_thai: rawOrder.trang_thai || 'GIU_CHO',
          tao_luc: rawOrder.tao_luc
        };
        const tickets = rawTickets.map((r, idx) => {
          const src = payload.items?.[idx] || {};
          const mapped = mappedItems[idx] || {};
          return {
            id: Number(r.ve_id || r.id),
            ve_id: Number(r.ve_id || r.id),
            ma_ve: r.ma_ve,
            cho_ngoi_id: r.cho_ngoi_id ?? mapped.cho_ngoi_id ?? null,
            ten_toa: src.ten_toa || (r.cho_ngoi_id ? 'Theo toa đã chọn' : 'Kèm người lớn'),
            so_cho: src.so_cho || (r.cho_ngoi_id ? `#${r.cho_ngoi_id}` : 'MIỄN VÉ'),
            ten_doi_tuong:
              DISCOUNT_GROUPS.find((d) => d.id === Number(r.doi_tuong_id ?? mapped.doi_tuong_id))?.ten_doi_tuong || '',
            doi_tuong_id: Number(r.doi_tuong_id ?? mapped.doi_tuong_id ?? 1),
            ho_ten_hk: r.ho_ten_hk || mapped.ho_ten_hk,
            loai_giay_to: mapped.loai_giay_to || 'CCCD',
            so_giay_to: mapped.so_giay_to || null,
            ngay_sinh_hk: mapped.ngay_sinh_hk || null,
            gia_goc: Number(r.gia_goc ?? 0),
            so_tien_giam: Number(r.so_tien_giam ?? 0),
            gia_ve: Number(r.gia_ve ?? 0),
            trang_thai: r.trang_thai || 'GIU_CHO'
          };
        });
        return ok({ order, tickets }, data.message);
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    cleanupExpiredMockHolds();

    const {
      chuyen_tau_id,
      ga_di_id,
      ga_den_id,
      nguoi_dat_id,
      ca_ban_ve_id,
      ho_ten_nguoi_dat,
      sdt_lien_he,
      email,
      kenh_ban,
      items
    } = payload;

    if (!items || items.length < 1 || items.length > 6) {
      return fail('ERR_GIO_VE_KHONG_HOP_LE', 'Mỗi đơn phải có từ 1 đến 6 vé (BR09)');
    }

    const adultCount = items.filter((i) => Number(i.doi_tuong_id) !== 5).length;
    const infantCount = items.filter((i) => Number(i.doi_tuong_id) === 5).length;
    if (infantCount > adultCount) {
      return fail('ERR_BR09_TRE_EM', 'Số vé trẻ em < 6 tuổi không được vượt quá số vé người lớn đi kèm (BR09)');
    }

    const trip = TRIPS.find((t) => t.id === Number(chuyen_tau_id));
    if (!trip || trip.trang_thai !== 'MO_BAN') {
      return fail('ERR_CHUYEN_KHONG_MO_BAN', 'Chuyến tàu chưa mở bán');
    }
    const stopDi = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_di_id));
    const stopDen = trip.lich_trinh_ga.find((s) => s.ga_id === Number(ga_den_id));
    if (!stopDi || !stopDen || stopDi.thu_tu_dung >= stopDen.thu_tu_dung) {
      return fail('ERR_INVALID_SEGMENT', 'Ga đi/ga đến không hợp lệ');
    }
    if (minutesBeforeDeparture(trip, stopDi.thu_tu_dung) < 30) {
      return fail('ERR_BR05_QUA_GIO_BAN', 'Đã quá hạn đóng bán vé trước giờ tàu chạy 30 phút (BR05)');
    }

    const neededSegments = [];
    for (let seg = stopDi.thu_tu_dung; seg < stopDen.thu_tu_dung; seg += 1) {
      neededSegments.push(seg);
    }

    const sortedSeatItems = items
      .filter((i) => i.cho_ngoi_id !== null)
      .slice()
      .sort((a, b) => a.cho_ngoi_id - b.cho_ngoi_id);

    for (const item of sortedSeatItems) {
      const seatObj = COACHES.flatMap((c) => c.seats).find((s) => s.id === item.cho_ngoi_id);
      if (!seatObj || seatObj.trang_thai !== 'HOAT_DONG') {
        return fail('ERR_GHE_BAO_TRI', `Chỗ ${item.so_cho || item.cho_ngoi_id} đang bảo trì`);
      }
      const conflict = mockStore.locks.find(
        (l) =>
          l.chuyen_tau_id === trip.id &&
          l.cho_ngoi_id === item.cho_ngoi_id &&
          neededSegments.includes(l.thu_tu_doan)
      );
      if (conflict) {
        return fail('ERR_GHE_DA_GIU', `Chỗ ${item.so_cho || item.cho_ngoi_id} đã có người giữ hoặc bán trên đoạn giao nhau!`);
      }
    }

    const hetHanLuc = new Date(Date.now() + 10 * 60 * 1000).toISOString();
    const orderId = mockStore.nextOrderId++;
    const gaDiObj = STATIONS.find((s) => s.id === Number(ga_di_id));
    const gaDenObj = STATIONS.find((s) => s.id === Number(ga_den_id));
    let tongTien = 0;
    const createdTickets = [];

    for (const item of items) {
      const discount = DISCOUNT_GROUPS.find((d) => d.id === Number(item.doi_tuong_id)) || DISCOUNT_GROUPS[0];
      let seatObj = null;
      let coachObj = null;
      let clsObj = null;
      if (item.cho_ngoi_id) {
        for (const c of COACHES) {
          const found = c.seats.find((s) => s.id === item.cho_ngoi_id);
          if (found) {
            seatObj = found;
            coachObj = c;
            clsObj = COACH_CLASSES.find((cl) => cl.id === c.hang_cho_id);
            break;
          }
        }
      }
      const price = seatObj
        ? calculateTicketPrice({
            kmDi: stopDi.km_tich_luy,
            kmDen: stopDen.km_tich_luy,
            donGiaKm: clsObj.don_gia_km,
            heSoTang: seatObj.he_so_tang,
            tyLeGiam: discount.ty_le_giam
          })
        : { giaGoc: 0, giaVe: 0, soTienGiam: 0 };

      tongTien += price.giaVe;
      const ticketId = mockStore.nextTicketId++;
      const ticket = {
        id: ticketId,
        ma_ve: `VE-${trip.mac_tau}-${String(ticketId).padStart(3, '0')}`,
        don_dat_ve_id: orderId,
        chuyen_tau_id: trip.id,
        mac_tau: trip.mac_tau,
        cho_ngoi_id: discount.chiem_cho ? item.cho_ngoi_id : null,
        ten_toa: coachObj ? coachObj.ten_toa : 'Kèm người lớn',
        so_cho: seatObj ? seatObj.so_cho : 'MIỄN VÉ',
        ga_di_id: Number(ga_di_id),
        ga_den_id: Number(ga_den_id),
        ten_ga_di: gaDiObj.ten_ga,
        ten_ga_den: gaDenObj.ten_ga,
        thu_tu_ga_di: stopDi.thu_tu_dung,
        thu_tu_ga_den: stopDen.thu_tu_dung,
        doi_tuong_id: discount.id,
        ten_doi_tuong: discount.ten_doi_tuong,
        ho_ten_hk: item.ho_ten_hk || 'Hành khách chưa nhập',
        loai_giay_to: item.loai_giay_to || (discount.id === 5 ? 'GIAY_KHAI_SINH' : discount.id === 2 ? 'THE_SV' : 'CCCD'),
        so_giay_to: item.so_giay_to || null,
        ngay_sinh_hk: item.ngay_sinh_hk || null,
        gia_goc: price.giaGoc,
        so_tien_giam: price.soTienGiam,
        gia_ve: price.giaVe,
        trang_thai: 'GIU_CHO',
        da_doi_ve: false,
        soat_ve_luc: null
      };
      createdTickets.push(ticket);
      mockStore.tickets.push(ticket);

      if (ticket.cho_ngoi_id) {
        for (const seg of neededSegments) {
          mockStore.locks.push({
            chuyen_tau_id: trip.id,
            cho_ngoi_id: ticket.cho_ngoi_id,
            thu_tu_doan: seg,
            ve_id: ticket.id,
            trang_thai: 'GIU_CHO',
            het_han_luc: hetHanLuc
          });
        }
      }
    }

    const order = {
      id: orderId,
      ma_don: `DDV-${trip.mac_tau}-${String(orderId).padStart(3, '0')}`,
      nguoi_dat_id: nguoi_dat_id ?? null,
      ca_ban_ve_id: ca_ban_ve_id ?? null,
      ho_ten_nguoi_dat,
      sdt_lien_he,
      email: email || null,
      kenh_ban: kenh_ban || 'ONLINE',
      tong_tien: tongTien,
      het_han_luc: hetHanLuc,
      trang_thai: 'GIU_CHO',
      tao_luc: new Date().toISOString(),
      request_key: null,
      phuong_thuc: null
    };
    mockStore.orders.unshift(order);

    return ok({ order, tickets: createdTickets }, 'Giữ chỗ thành công (hiệu lực 10 phút)');
  },

  // 7. POST /payments (khớp Đợt 2: don_dat_ve_id, so_tien, phuong_thuc, request_key, ca_ban_ve_id -> { payment, tickets })
  async confirmPayment({ don_dat_ve_id, phuong_thuc, request_key, ca_ban_ve_id, items_passenger_info, ma_don, tong_tien }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post(
          '/payments',
          {
            don_dat_ve_id: Number(don_dat_ve_id),
            so_tien: Number(tong_tien ?? 0),
            phuong_thuc,
            request_key,
            ca_ban_ve_id: ca_ban_ve_id ? Number(ca_ban_ve_id) : null
          },
          {
            headers: {
              'Idempotency-Key': request_key
            }
          }
        );
        if (!data.success) return data;
        const payment = data.data?.payment || (Array.isArray(data.data) ? data.data[0] : data.data) || {};
        const tickets = Array.isArray(data.data?.tickets) ? data.data.tickets : [];
        return ok(
          {
            order: {
              id: Number(payment.don_dat_ve_id || don_dat_ve_id),
              ma_don: payment.ma_don || ma_don || `DDV-${don_dat_ve_id}`,
              tong_tien: Number(payment.so_tien ?? tong_tien ?? 0),
              request_key: payment.request_key || request_key,
              da_xu_ly_truoc_do: Boolean(payment.da_xu_ly_truoc_do)
            },
            payment,
            tickets
          },
          data.message
        );
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();

    const order = mockStore.orders.find((o) => o.id === Number(don_dat_ve_id));
    if (!order) return fail('ERR_NOT_FOUND', 'Không tìm thấy đơn đặt vé');

    const existingPayment = mockStore.payments.find((p) => p.request_key === request_key);
    if (existingPayment) {
      if (existingPayment.don_dat_ve_id !== order.id || existingPayment.phuong_thuc !== phuong_thuc) {
        return fail('ERR_TRUNG_REQUEST_KEY', 'request_key đã được sử dụng cho giao dịch khác (BR10)');
      }
      const existingTickets = mockStore.tickets.filter((t) => t.don_dat_ve_id === order.id);
      return ok({ order, tickets: existingTickets, idempotent: true }, 'Đã ghi nhận thanh toán trước đó (Idempotent)');
    }

    if (order.trang_thai !== 'GIU_CHO') {
      return fail('ERR_TRANG_THAI_DON', 'Đơn đặt vé không ở trạng thái GIU_CHO');
    }

    if (order.het_han_luc && new Date(order.het_han_luc).getTime() < Date.now()) {
      cleanupExpiredMockHolds();
      return fail('ERR_HET_HAN_TTL', 'Đã quá thời hạn giữ chỗ 10 phút! Giao dịch bị hủy (ROLLBACK).');
    }

    if (items_passenger_info && items_passenger_info.length > 0) {
      for (const info of items_passenger_info) {
        const t = mockStore.tickets.find((tk) => tk.id === info.ticket_id);
        if (t) {
          t.ho_ten_hk = info.ho_ten_hk;
          if (info.loai_giay_to) t.loai_giay_to = info.loai_giay_to;
          t.so_giay_to = info.so_giay_to || null;
          if (info.ngay_sinh_hk !== undefined) t.ngay_sinh_hk = info.ngay_sinh_hk || null;
        }
      }
    }

    order.trang_thai = 'DA_THANH_TOAN';
    order.request_key = request_key;
    order.phuong_thuc = phuong_thuc;

    mockStore.payments.push({
      id: mockStore.nextPaymentId++,
      don_dat_ve_id: order.id,
      ca_ban_ve_id: ca_ban_ve_id ?? null,
      phuong_thuc,
      so_tien: order.tong_tien,
      request_key,
      trang_thai: 'THANH_CONG'
    });

    const ticketIds = new Set();
    mockStore.tickets.forEach((t) => {
      if (t.don_dat_ve_id === order.id) {
        t.trang_thai = 'DA_XUAT';
        ticketIds.add(t.id);
      }
    });
    mockStore.locks.forEach((l) => {
      if (ticketIds.has(l.ve_id)) {
        l.trang_thai = 'DA_XUAT';
        l.het_han_luc = null;
      }
    });

    if (phuong_thuc === 'TIEN_MAT' && ca_ban_ve_id) {
      const shift = mockStore.shifts.find((s) => s.id === Number(ca_ban_ve_id) && s.trang_thai === 'DANG_MO');
      if (shift) shift.tien_thu_tien_mat += order.tong_tien;
    }

    return ok(
      { order, tickets: mockStore.tickets.filter((t) => t.don_dat_ve_id === order.id) },
      'Thanh toán thành công & đã xuất vé điện tử'
    );
  },

  // 8. GET /orders/my (khớp Đợt 2: trả đủ mác tàu, tên ga, toa, chỗ, hạng, đối tượng)
  async getMyOrders({ ma_ve, sdt_lien_he, actor_id, actor_role } = {}) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get('/orders/my', {
          params: {
            ma_ve: ma_ve || undefined,
            sdt_lien_he: sdt_lien_he || undefined
          }
        });
        if (!data.success) return data;
        const rows = Array.isArray(data.data) ? data.data : [];
        const tickets = rows
          .filter((r) => r.ve_id || r.ma_ve)
          .map((r) => ({
            id: Number(r.ve_id || r.id),
            ve_id: Number(r.ve_id || r.id),
            ma_ve: r.ma_ve,
            don_dat_ve_id: Number(r.don_dat_ve_id || r.don_id),
            ma_don: r.ma_don,
            chuyen_tau_id: Number(r.chuyen_tau_id),
            mac_tau: r.mac_tau || '—',
            ngay_khoi_hanh: r.ngay_khoi_hanh || null,
            ga_di_id: Number(r.ga_di_id),
            ma_ga_di: r.ma_ga_di || '',
            ten_ga_di: r.ten_ga_di || '—',
            ga_den_id: Number(r.ga_den_id),
            ma_ga_den: r.ma_ga_den || '',
            ten_ga_den: r.ten_ga_den || '—',
            cho_ngoi_id: r.cho_ngoi_id ? Number(r.cho_ngoi_id) : null,
            ma_toa: r.ma_toa || '',
            ten_toa: r.ten_toa || (r.cho_ngoi_id ? '—' : 'Kèm người lớn'),
            so_cho: r.so_cho || (r.cho_ngoi_id ? `#${r.cho_ngoi_id}` : 'MIỄN VÉ'),
            ma_hang: r.ma_hang || '',
            ten_hang: r.ten_hang || '',
            doi_tuong_id: Number(r.doi_tuong_id || 1),
            ten_doi_tuong: r.ten_doi_tuong || '—',
            ho_ten_hk: r.ho_ten_hk,
            gia_goc: Number(r.gia_goc || 0),
            so_tien_giam: Number(r.so_tien_giam || 0),
            gia_ve: Number(r.gia_ve || 0),
            trang_thai: r.trang_thai_ve || r.trang_thai,
            trang_thai_don: r.trang_thai_don || null,
            soat_ve_luc: r.soat_ve_luc || null
          }));
        return ok({ orders: rows, tickets });
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay(120);
    cleanupExpiredMockHolds();
    let visibleOrders = mockStore.orders.slice();
    let tickets = mockStore.tickets.slice();

    if (actor_role === 'A04' && actor_id) {
      const ownOrderIds = new Set(visibleOrders.filter((o) => o.nguoi_dat_id === Number(actor_id)).map((o) => o.id));
      visibleOrders = visibleOrders.filter((o) => ownOrderIds.has(o.id));
      tickets = tickets.filter((t) => ownOrderIds.has(t.don_dat_ve_id));
    }

    if (ma_ve) {
      tickets = tickets.filter((t) => t.ma_ve.toLowerCase().includes(ma_ve.trim().toLowerCase()));
    }
    if (sdt_lien_he) {
      const matchedOrderIds = new Set(
        visibleOrders.filter((o) => o.sdt_lien_he.includes(sdt_lien_he.trim())).map((o) => o.id)
      );
      tickets = tickets.filter((t) => matchedOrderIds.has(t.don_dat_ve_id));
    }
    return ok({
      orders: visibleOrders,
      tickets
    });
  },

  // 9. POST /refunds (khớp Đợt 2: ve_id, ly_do, ca_ban_ve_id)
  async refundTicket({ ve_id, ly_do, ca_ban_ve_id, actor_id }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/refunds', {
          ve_id: Number(ve_id),
          ly_do,
          ca_ban_ve_id: ca_ban_ve_id ? Number(ca_ban_ve_id) : null
        });
        if (!data.success) return data;
        const first = Array.isArray(data.data) ? data.data[0] || {} : data.data || {};
        return ok({
          ticket: first,
          ty_le_phi: Number(first.ty_le_phi || 0),
          phi_phat: Number(first.phi_phat || 0),
          tien_hoan_tra: Number(first.tien_hoan_tra || 0)
        }, data.message);
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    const ticket = mockStore.tickets.find((t) => t.id === Number(ve_id));
    if (!ticket) return fail('ERR_NOT_FOUND', 'Không tìm thấy vé');
    if (ticket.trang_thai !== 'DA_XUAT') {
      return fail('ERR_KHONG_THE_HOAN', `Vé đang ở trạng thái ${ticket.trang_thai}, không thể hoàn (BR11/BR12)`);
    }

    const sameOrderValid = mockStore.tickets.filter(
      (t) => t.don_dat_ve_id === ticket.don_dat_ve_id && (t.trang_thai === 'DA_XUAT' || t.trang_thai === 'DA_SOAT')
    );
    const remainingAdults = sameOrderValid.filter((t) => t.id !== ticket.id && t.doi_tuong_id !== 5).length;
    const remainingInfants = sameOrderValid.filter((t) => t.id !== ticket.id && t.doi_tuong_id === 5).length;
    if (remainingInfants > remainingAdults) {
      return fail('ERR_BR09_TRE_EM', 'Không thể hoàn vé người lớn cuối cùng khi đơn vẫn còn vé trẻ em < 6 tuổi đi kèm (BR09)');
    }

    const trip = TRIPS.find((tr) => tr.id === ticket.chuyen_tau_id);
    const mins = minutesBeforeDeparture(trip, ticket.thu_tu_ga_di);
    if (mins < 240) {
      return fail('ERR_QUA_HAN_HOAN_4H', 'Đã dưới 4 giờ trước giờ tàu rời ga đi, hệ thống từ chối hoàn vé (BR11)');
    }

    const feeRate = mins >= 1440 ? 0.1 : 0.2;
    const phiPhat = Math.round((ticket.gia_ve * feeRate) / 1000) * 1000;
    const tienHoanTra = ticket.gia_ve - phiPhat;

    ticket.trang_thai = 'DA_HUY';
    mockStore.locks = mockStore.locks.filter((l) => l.ve_id !== ticket.id);

    mockStore.refundsExchanges.push({
      id: mockStore.refundsExchanges.length + 1,
      ve_cu_id: ticket.id,
      ve_moi_id: null,
      nhan_vien_duyet_id: actor_id ?? null,
      ca_ban_ve_id: ca_ban_ve_id ?? null,
      loai_yeu_cau: 'HOAN_VE',
      ty_le_phi: feeRate * 100,
      phi_phat: phiPhat,
      tien_hoan_tra: tienHoanTra,
      tien_chenh_lech: 0,
      ly_do: ly_do || 'Khách yêu cầu hoàn vé',
      thuc_hien_luc: new Date().toISOString()
    });

    if (ca_ban_ve_id) {
      const shift = mockStore.shifts.find((s) => s.id === Number(ca_ban_ve_id) && s.trang_thai === 'DANG_MO');
      if (shift) shift.tien_hoan_tien_mat += tienHoanTra;
    }

    return ok({ ticket, phi_phat: phiPhat, tien_hoan_tra: tienHoanTra }, `Hoàn vé thành công (phí ${feeRate * 100}%)`);
  },

  // 10. POST /exchanges (khớp Đợt 2: ca_ban_ve_id)
  async exchangeTicket({
    ve_cu_id,
    chuyen_tau_moi_id,
    cho_ngoi_moi_id,
    ga_di_moi_id,
    ga_den_moi_id,
    ca_ban_ve_id,
    ly_do,
    actor_role,
    actor_id
  }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/exchanges', {
          ve_cu_id: Number(ve_cu_id),
          chuyen_tau_moi_id: Number(chuyen_tau_moi_id),
          cho_ngoi_moi_id: Number(cho_ngoi_moi_id),
          ga_di_moi_id: Number(ga_di_moi_id),
          ga_den_moi_id: Number(ga_den_moi_id),
          ca_ban_ve_id: ca_ban_ve_id ? Number(ca_ban_ve_id) : null,
          ly_do: ly_do || 'Đổi chỗ tại quầy'
        });
        if (!data.success) return data;
        const first = Array.isArray(data.data) ? data.data[0] || {} : data.data || {};
        return ok({ tien_chenh_lech: Number(first.tien_chenh_lech || 0), raw: first }, data.message);
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    if (!hasCounterRole(actor_role)) {
      return fail('ERR_FORBIDDEN', 'Chỉ Nhân viên bán & soát vé (A03) mới được đổi vé tại quầy');
    }
    const oldTicket = mockStore.tickets.find((t) => t.id === Number(ve_cu_id));
    if (!oldTicket) return fail('ERR_NOT_FOUND', 'Không tìm thấy vé cần đổi');
    if (oldTicket.trang_thai !== 'DA_XUAT') {
      return fail('ERR_KHONG_THE_DOI', 'Chỉ hỗ trợ đổi vé ở trạng thái DA_XUAT');
    }
    if (oldTicket.da_doi_ve) {
      return fail('ERR_DA_DOI_ROI', 'Vé này đã từng đổi hoặc sinh ra từ đổi vé, không được đổi tiếp (UC14)');
    }
    const trip = TRIPS.find((tr) => tr.id === oldTicket.chuyen_tau_id);
    if (minutesBeforeDeparture(trip, oldTicket.thu_tu_ga_di) < 1440) {
      return fail('ERR_QUA_HAN_DOI_24H', 'Chỉ được đổi vé trước giờ tàu chạy tối thiểu 24 giờ');
    }

    let newSeat = null;
    let newCoach = null;
    let newCls = null;
    for (const c of COACHES) {
      const found = c.seats.find((s) => s.id === Number(cho_ngoi_moi_id));
      if (found) {
        newSeat = found;
        newCoach = c;
        newCls = COACH_CLASSES.find((cl) => cl.id === c.hang_cho_id);
        break;
      }
    }
    if (!newSeat || newSeat.trang_thai === 'BAO_TRI') {
      return fail('ERR_GHE_KHONG_HOP_LE', 'Chỗ ngồi mới không hợp lệ hoặc đang bảo trì');
    }

    const neededSegments = [];
    for (let seg = oldTicket.thu_tu_ga_di; seg < oldTicket.thu_tu_ga_den; seg += 1) {
      neededSegments.push(seg);
    }
    const conflict = mockStore.locks.find(
      (l) =>
        l.chuyen_tau_id === oldTicket.chuyen_tau_id &&
        l.cho_ngoi_id === newSeat.id &&
        l.ve_id !== oldTicket.id &&
        neededSegments.includes(l.thu_tu_doan)
    );
    if (conflict) {
      return fail('ERR_GHE_DA_GIU', `Ghế mới ${newSeat.so_cho} đã có người giữ/mua! Đã ROLLBACK giữ nguyên vé cũ.`);
    }

    const stopDi = trip.lich_trinh_ga.find((s) => s.thu_tu_dung === oldTicket.thu_tu_ga_di);
    const stopDen = trip.lich_trinh_ga.find((s) => s.thu_tu_dung === oldTicket.thu_tu_ga_den);
    const discount = DISCOUNT_GROUPS.find((d) => d.id === oldTicket.doi_tuong_id) || DISCOUNT_GROUPS[0];
    const newPrice = calculateTicketPrice({
      kmDi: stopDi.km_tich_luy,
      kmDen: stopDen.km_tich_luy,
      donGiaKm: newCls.don_gia_km,
      heSoTang: newSeat.he_so_tang,
      tyLeGiam: discount.ty_le_giam
    });

    const chenhLech = newPrice.giaVe - oldTicket.gia_ve;
    oldTicket.trang_thai = 'DA_DOI';
    oldTicket.da_doi_ve = true;
    mockStore.locks = mockStore.locks.filter((l) => l.ve_id !== oldTicket.id);

    const newTicketId = mockStore.nextTicketId++;
    const newTicket = {
      ...oldTicket,
      id: newTicketId,
      ma_ve: `VE-${trip.mac_tau}-${String(newTicketId).padStart(3, '0')}`,
      cho_ngoi_id: newSeat.id,
      ten_toa: newCoach.ten_toa,
      so_cho: newSeat.so_cho,
      gia_goc: newPrice.giaGoc,
      so_tien_giam: newPrice.soTienGiam,
      gia_ve: newPrice.giaVe,
      trang_thai: 'DA_XUAT',
      da_doi_ve: true
    };
    mockStore.tickets.push(newTicket);
    for (const seg of neededSegments) {
      mockStore.locks.push({
        chuyen_tau_id: trip.id,
        cho_ngoi_id: newSeat.id,
        thu_tu_doan: seg,
        ve_id: newTicket.id,
        trang_thai: 'DA_XUAT',
        het_han_luc: null
      });
    }

    mockStore.refundsExchanges.push({
      id: mockStore.refundsExchanges.length + 1,
      ve_cu_id: oldTicket.id,
      ve_moi_id: newTicket.id,
      nhan_vien_duyet_id: actor_id ?? null,
      ca_ban_ve_id: ca_ban_ve_id ?? null,
      loai_yeu_cau: 'DOI_VE',
      ty_le_phi: 0,
      phi_phat: 0,
      tien_hoan_tra: 0,
      tien_chenh_lech: chenhLech,
      ly_do: 'Đổi chỗ tại quầy',
      thuc_hien_luc: new Date().toISOString()
    });

    if (ca_ban_ve_id) {
      const shift = mockStore.shifts.find((s) => s.id === Number(ca_ban_ve_id) && s.trang_thai === 'DANG_MO');
      if (shift) shift.chenh_lech_doi_ve += chenhLech;
    }

    return ok({ oldTicket, newTicket, tien_chenh_lech: chenhLech }, 'Đổi vé nguyên tử thành công');
  },

  // 11. POST /checkin
  async checkinTicket({ ma_ve, actor_role }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/checkin', { ma_ve });
        return data;
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    if (!hasCounterRole(actor_role)) {
      return fail('ERR_FORBIDDEN', 'Chỉ Nhân viên bán & soát vé (A03) mới được soát vé lên tàu');
    }
    const ticket = mockStore.tickets.find((t) => t.ma_ve.toLowerCase() === ma_ve.trim().toLowerCase());
    if (!ticket) return fail('ERR_NOT_FOUND', 'Không tìm thấy mã vé');
    if (ticket.trang_thai === 'DA_SOAT') {
      return fail('ERR_DA_SOAT_ROI', 'Vé này đã được soát trước đó, chặn quét lặp (BR12)');
    }
    if (ticket.trang_thai !== 'DA_XUAT') {
      return fail('ERR_VE_KHONG_HOP_LE', `Vé đang ở trạng thái ${ticket.trang_thai}, không hợp lệ để lên tàu`);
    }
    ticket.trang_thai = 'DA_SOAT';
    ticket.soat_ve_luc = new Date().toISOString();
    return ok(ticket, 'Soát vé thành công! Mời hành khách lên tàu.');
  },

  // 12. POST /shifts/open (operationController nhận ga_id, tien_dau_ca)
  async openShift({ nhan_vien_id = 3, ga_id = 1, tien_dau_ca = 0, actor_role }) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/shifts/open', { ga_id, tien_dau_ca });
        return data;
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    if (!hasCounterRole(actor_role)) {
      return fail('ERR_FORBIDDEN', 'Chỉ Nhân viên bán & soát vé (A03) mới có quyền mở ca bán vé');
    }
    const staff = MOCK_USERS.find((u) => u.id === Number(nhan_vien_id)) || MOCK_USERS[2];
    const gaObj = STATIONS.find((s) => s.id === (ga_id || staff.ga_cong_tac_id || 1)) || STATIONS[0];
    const existing = mockStore.shifts.find((s) => s.nhan_vien_id === staff.id && s.trang_thai === 'DANG_MO');
    if (existing) {
      return fail('ERR_CA_DANG_MO', 'Mỗi nhân viên chỉ được mở tối đa 01 ca tại một thời điểm (BR14)');
    }
    const shift = {
      id: mockStore.nextShiftId++,
      nhan_vien_id: staff.id,
      ten_nhan_vien: staff.ho_ten,
      ga_id: gaObj.id,
      ten_ga: gaObj.ten_ga,
      mo_ca_luc: new Date().toISOString(),
      dong_ca_luc: null,
      tien_dau_ca: Number(tien_dau_ca),
      tien_thu_tien_mat: 0,
      tien_hoan_tien_mat: 0,
      chenh_lech_doi_ve: 0,
      tien_kiem_dem: null,
      chenh_lech: null,
      trang_thai: 'DANG_MO'
    };
    mockStore.shifts.unshift(shift);
    return ok(shift, 'Mở ca bán vé thành công');
  },

  // 13. POST /shifts/close (khớp Đợt 2: ca_ban_ve_id, tien_kiem_dem)
  async closeShift({ ca_ban_ve_id, ca_id, tien_kiem_dem, actor_role }) {
    const resolvedId = ca_ban_ve_id ?? ca_id;
    if (!USE_MOCK) {
      try {
        const { data } = await http.post('/shifts/close', {
          ca_ban_ve_id: Number(resolvedId),
          tien_kiem_dem: Number(tien_kiem_dem)
        });
        if (!data.success) return data;
        const first = Array.isArray(data.data) ? data.data[0] || {} : data.data || {};
        return ok(
          {
            shift: first,
            ky_vong: Number(first.tien_he_thong_du_kien ?? 0)
          },
          data.message
        );
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    if (!hasCounterRole(actor_role)) {
      return fail('ERR_FORBIDDEN', 'Chỉ Nhân viên bán & soát vé (A03) mới có quyền đóng ca bán vé');
    }
    const shift = mockStore.shifts.find((s) => s.id === Number(ca_id) && s.trang_thai === 'DANG_MO');
    if (!shift) return fail('ERR_KHONG_CO_CA_MO', 'Không tìm thấy ca đang mở');
    const kyVong = shift.tien_dau_ca + shift.tien_thu_tien_mat + shift.chenh_lech_doi_ve - shift.tien_hoan_tien_mat;
    shift.tien_kiem_dem = Number(tien_kiem_dem);
    shift.chenh_lech = shift.tien_kiem_dem - kyVong;
    shift.dong_ca_luc = new Date().toISOString();
    shift.trang_thai = 'DA_DONG';
    return ok({ shift, ky_vong: kyVong }, 'Đóng ca & đối soát thành công');
  },

  // 13b. GET /shifts (gọi thật API Đợt 2, hỗ trợ lọc ?trang_thai=DANG_MO)
  async getShifts(params = {}) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get('/shifts', {
          params: {
            trang_thai: params.trang_thai || undefined
          }
        });
        if (!data.success) return data;
        const rows = Array.isArray(data.data) ? data.data : [];
        const normalized = rows.map((r) => ({
          ...r,
          id: Number(r.ca_ban_ve_id),
          ca_ban_ve_id: Number(r.ca_ban_ve_id),
          nhan_vien_id: Number(r.nhan_vien_id),
          ten_nhan_vien: r.nhan_vien,
          ga_id: Number(r.ga_id),
          ten_ga: r.ten_ga || r.ma_ga,
          tien_dau_ca: Number(r.tien_dau_ca || 0),
          tien_thu_tien_mat: Number(r.thu_tien_mat || 0),
          tien_hoan_tien_mat: Number(r.tien_hoan || 0),
          chenh_lech_doi_ve: Number(r.tien_chenh_lech_doi || 0),
          tien_mat_du_kien: Number(r.tien_mat_du_kien || 0),
          tien_kiem_dem: r.tien_kiem_dem !== null && r.tien_kiem_dem !== undefined ? Number(r.tien_kiem_dem) : null,
          chenh_lech: r.chenh_lech !== null && r.chenh_lech !== undefined ? Number(r.chenh_lech) : null
        }));
        return ok(normalized);
      } catch (err) {
        return extractApiError(err);
      }
    }
    const filtered = params.trang_thai
      ? mockStore.shifts.filter((s) => s.trang_thai === params.trang_thai)
      : mockStore.shifts;
    return ok(filtered);
  },

  // 14. GET /reports (khớp Đợt 2: summary, doanh_thu_theo_ngay, doanh_thu_theo_chuyen, lap_day_doan, doi_soat_ca, segmentStats, byTrain, trips)
  async getReports(tripId = null, actor_role) {
    if (!USE_MOCK) {
      try {
        const { data } = await http.get('/reports', {
          params: tripId ? { chuyen_tau_id: tripId } : {}
        });
        if (!data.success) return data;
        const d = data.data || {};
        return ok({
          summary: {
            tong_thanh_toan: Number(d.summary?.tong_thanh_toan || 0),
            tong_hoan_tra: Number(d.summary?.tong_hoan_tra || 0),
            tong_phi_phat: Number(d.summary?.tong_phi_phat || 0),
            doanh_thu_rong: Number(d.summary?.doanh_thu_rong || 0),
            tong_ve_hieu_luc: Number(d.summary?.tong_ve_hieu_luc || 0)
          },
          doanh_thu_theo_ngay: d.doanh_thu_theo_ngay || [],
          doanh_thu_theo_chuyen: d.doanh_thu_theo_chuyen || [],
          lap_day_doan: d.lap_day_doan || [],
          doi_soat_ca: d.doi_soat_ca || [],
          segmentStats: d.segmentStats || [],
          byTrain: d.byTrain || [],
          trips: d.trips || []
        });
      } catch (err) {
        return extractApiError(err);
      }
    }
    await delay();
    if (actor_role && actor_role !== 'A01' && actor_role !== 'A02') {
      return fail('ERR_FORBIDDEN', 'Chỉ Quản trị viên (A01) và Điều hành (A02) mới được xem báo cáo doanh thu & lấp đầy');
    }
    cleanupExpiredMockHolds();

    const paidTotal = mockStore.payments
      .filter((p) => p.trang_thai === 'THANH_CONG')
      .reduce((acc, p) => acc + p.so_tien, 0);
    const exchangeDiff = mockStore.refundsExchanges
      .filter((r) => r.loai_yeu_cau === 'DOI_VE')
      .reduce((acc, r) => acc + r.tien_chenh_lech, 0);
    const refundTotal = mockStore.refundsExchanges
      .filter((r) => r.loai_yeu_cau === 'HOAN_VE')
      .reduce((acc, r) => acc + r.tien_hoan_tra, 0);

    const netRevenue = paidTotal + exchangeDiff - refundTotal;

    const trip = TRIPS.find((t) => t.id === Number(tripId)) || TRIPS[0];
    const totalSeats = trip.toa_ids.reduce((acc, tid) => {
      const coach = COACHES.find((c) => c.id === tid);
      return acc + coach.seats.filter((s) => s.trang_thai === 'HOAT_DONG').length;
    }, 0);

    const segmentStats = [];
    for (let i = 0; i < trip.lich_trinh_ga.length - 1; i += 1) {
      const s1 = trip.lich_trinh_ga[i];
      const s2 = trip.lich_trinh_ga[i + 1];
      const ga1 = STATIONS.find((st) => st.id === s1.ga_id);
      const ga2 = STATIONS.find((st) => st.id === s2.ga_id);
      const occupied = mockStore.locks.filter(
        (l) => l.chuyen_tau_id === trip.id && l.thu_tu_doan === s1.thu_tu_dung
      ).length;
      segmentStats.push({
        thu_tu_doan: s1.thu_tu_dung,
        chang: `${ga1.ten_ga} → ${ga2.ten_ga}`,
        so_cho_da_giu_ban: occupied,
        tong_cho: totalSeats,
        ty_le_lap_day: Number(((occupied / totalSeats) * 100).toFixed(2))
      });
    }

    const byTrain = TRIPS.map((t) => {
      const trainRevenue = mockStore.tickets
        .filter((tk) => tk.chuyen_tau_id === t.id && (tk.trang_thai === 'DA_XUAT' || tk.trang_thai === 'DA_SOAT'))
        .reduce((acc, tk) => acc + tk.gia_ve, 0);
      const trainTickets = mockStore.tickets.filter(
        (tk) => tk.chuyen_tau_id === t.id && (tk.trang_thai === 'DA_XUAT' || tk.trang_thai === 'DA_SOAT')
      ).length;
      return {
        trip_id: t.id,
        mac_tau: t.mac_tau,
        ten_tuyen: t.ten_tuyen,
        so_ve_hieu_luc: trainTickets,
        doanh_thu: trainRevenue
      };
    });

    return ok({
      summary: {
        tong_thanh_toan: paidTotal,
        chenh_lech_doi_ve: exchangeDiff,
        tong_hoan_tra: refundTotal,
        doanh_thu_rong: netRevenue,
        tong_ve_hieu_luc: mockStore.tickets.filter((t) => t.trang_thai === 'DA_XUAT' || t.trang_thai === 'DA_SOAT').length
      },
      segmentStats,
      byTrain,
      trips: TRIPS.map((t) => ({ id: t.id, mac_tau: t.mac_tau, ten_tuyen: t.ten_tuyen }))
    });
  }
};
