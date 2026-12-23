import { useEffect, useMemo, useState } from 'react';
import {
  Alert,
  App,
  Badge,
  Button,
  Card,
  Col,
  Divider,
  Empty,
  Form,
  Input,
  List,
  Modal,
  Radio,
  Row,
  Select,
  Space,
  Table,
  Tabs,
  Tag,
  Typography
} from 'antd';
import { ClockCircleOutlined, SearchOutlined, ShoppingCartOutlined, SwapOutlined, UserAddOutlined } from '@ant-design/icons';
import { useNavigate } from 'react-router-dom';
import { apiService } from '../services/api';
import SeatMapGrid from '../components/SeatMapGrid';
import { formatDateTime, formatVnd } from '../utils/format';

const { Title, Text } = Typography;

export default function SearchAndSeatsPage({ currentUser, onHoldCreated }) {
  const { message } = App.useApp();
  const navigate = useNavigate();
  const [stations, setStations] = useState([]);
  const [discountGroups, setDiscountGroups] = useState([]);
  const defaultTravelDate = new Date(Date.now() + 3 * 86400000).toISOString().slice(0, 10);
  const [gaDiId, setGaDiId] = useState(1);
  const [gaDenId, setGaDenId] = useState(7);
  const [ngayDi, setNgayDi] = useState(apiService.isMockMode() ? '' : defaultTravelDate);
  const [tripType, setTripType] = useState('ONE_WAY');
  const [loadingTrips, setLoadingTrips] = useState(false);
  const [trips, setTrips] = useState([]);
  const [selectedTrip, setSelectedTrip] = useState(null);
  const [seatData, setSeatData] = useState(null);
  const [loadingSeats, setLoadingSeats] = useState(false);
  const [activeCoachKey, setActiveCoachKey] = useState('1');
  const [cart, setCart] = useState([]);
  const [holding, setHolding] = useState(false);
  const [scheduleTrip, setScheduleTrip] = useState(null);
  const [activeShift, setActiveShift] = useState(null);
  const [shiftChecked, setShiftChecked] = useState(false);
  const [bookerForm] = Form.useForm();

  useEffect(() => {
    apiService.getStations().then((res) => {
      if (res.success) {
        setStations(res.data.stations);
        setDiscountGroups(res.data.discountGroups);
      }
    });
  }, []);

  // Lấy ca bán vé DANG_MO thực tế từ API cho nhân viên quầy A03 (không hardcode ca_ban_ve_id = 1)
  useEffect(() => {
    if (currentUser?.vai_tro === 'A03') {
      apiService.getShifts({ trang_thai: 'DANG_MO' }).then((res) => {
        if (res.success && Array.isArray(res.data)) {
          setActiveShift(res.data[0] || null);
        } else {
          setActiveShift(null);
        }
        setShiftChecked(true);
      });
    } else {
      setActiveShift(null);
      setShiftChecked(true);
    }
  }, [currentUser?.id, currentUser?.vai_tro]);

  useEffect(() => {
    if (currentUser) {
      bookerForm.setFieldsValue({
        ho_ten_nguoi_dat: currentUser.ho_ten,
        sdt_lien_he: currentUser.sdt,
        email: currentUser.email
      });
    }
  }, [currentUser, bookerForm]);

  const handleSearch = async () => {
    if (!gaDiId || !gaDenId || gaDiId === gaDenId) {
      message.warning('Vui lòng chọn Ga đi và Ga đến khác nhau');
      return;
    }
    setLoadingTrips(true);
    setSelectedTrip(null);
    setSeatData(null);
    setCart([]);
    try {
      const dateParam = ngayDi || (apiService.isMockMode() ? 'ALL' : defaultTravelDate);
      const res = await apiService.searchTrips({ ga_di_id: gaDiId, ga_den_id: gaDenId, ngay_di: dateParam });
      if (res.success) {
        setTrips(res.data);
        if (res.data.length === 0) {
          message.info('Không tìm thấy chuyến tàu đi qua cặp ga này');
        }
      } else {
        message.error(res.message);
      }
    } finally {
      setLoadingTrips(false);
    }
  };

  useEffect(() => {
    handleSearch();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const handleSelectTrip = async (trip) => {
    setSelectedTrip(trip);
    setCart([]);
    setLoadingSeats(true);
    try {
      const res = await apiService.getTripSeats(trip.id, { ga_di_id: gaDiId, ga_den_id: gaDenId, tripMeta: trip });
      if (res.success) {
        setSeatData(res.data);
        if (res.data.coaches.length > 0) {
          setActiveCoachKey(String(res.data.coaches[0].id));
        }
      } else {
        message.error(res.message);
      }
    } finally {
      setLoadingSeats(false);
    }
  };

  const handleToggleSeat = (coach, seat) => {
    const exists = cart.find((item) => item.cho_ngoi_id === seat.id);
    if (exists) {
      setCart((prev) => prev.filter((item) => item.cho_ngoi_id !== seat.id));
      return;
    }
    if (cart.length >= 6) {
      message.warning('Mỗi đơn chỉ được đặt tối đa 6 vé (BR09)');
      return;
    }
    setCart((prev) => [
      ...prev,
      {
        key: `seat-${seat.id}`,
        cho_ngoi_id: seat.id,
        so_cho: seat.so_cho,
        ten_toa: coach.ten_toa,
        tang_giuong: seat.tang_giuong,
        he_so_tang: seat.he_so_tang,
        don_gia_km: coach.don_gia_km,
        doi_tuong_id: 1,
        ho_ten_hk: '',
        loai_giay_to: 'CCCD',
        so_giay_to: ''
      }
    ]);
  };

  const handleAddInfantTicket = () => {
    if (cart.length >= 6) {
      message.warning('Mỗi đơn chỉ được đặt tối đa 6 vé (BR09)');
      return;
    }
    const adultCount = cart.filter((i) => i.doi_tuong_id !== 5).length;
    const infantCount = cart.filter((i) => i.doi_tuong_id === 5).length;
    if (infantCount >= adultCount) {
      message.warning('Số trẻ em < 6 tuổi không được vượt quá số vé người lớn đi kèm (BR09)');
      return;
    }
    setCart((prev) => [
      ...prev,
      {
        key: `infant-${Date.now()}`,
        cho_ngoi_id: null,
        so_cho: 'MIỄN VÉ',
        ten_toa: 'Kèm người lớn',
        tang_giuong: null,
        he_so_tang: 0,
        don_gia_km: 0,
        doi_tuong_id: 5,
        ho_ten_hk: '',
        loai_giay_to: 'GIAY_KHAI_SINH',
        so_giay_to: '',
        ngay_sinh_hk: ''
      }
    ]);
  };

  const estimatedCart = useMemo(() => {
    if (!seatData) return { items: [], total: 0 };
    const km = seatData.trip.km_den - seatData.trip.km_di;
    let total = 0;
    const items = cart.map((item) => {
      const discount = discountGroups.find((d) => d.id === item.doi_tuong_id) || { ty_le_giam: 0 };
      if (!item.cho_ngoi_id || item.doi_tuong_id === 5) {
        return { ...item, gia_du_tinh: 0 };
      }
      const raw = km * item.don_gia_km * item.he_so_tang;
      const finalPrice = Math.round((raw * (1 - discount.ty_le_giam / 100)) / 1000) * 1000;
      total += finalPrice;
      return { ...item, gia_du_tinh: finalPrice };
    });
    return { items, total };
  }, [cart, seatData, discountGroups]);

  const handleHoldSeats = async () => {
    if (!currentUser) {
      message.info('Vui lòng đăng nhập để giữ chỗ & thanh toán');
      navigate('/login');
      return;
    }
    if (cart.length === 0) {
      message.warning('Vui lòng chọn ít nhất 1 chỗ ngồi');
      return;
    }
    if (currentUser?.vai_tro === 'A03' && !activeShift?.ca_ban_ve_id) {
      message.warning('Bạn chưa mở ca bán vé. Vui lòng vào mục "4. Quầy & Ca" để mở ca trước khi đặt vé tại quầy.');
      return;
    }
    try {
      const values = await bookerForm.validateFields();
      setHolding(true);
      const res = await apiService.createHold({
        chuyen_tau_id: selectedTrip.id,
        ga_di_id: gaDiId,
        ga_den_id: gaDenId,
        nguoi_dat_id: currentUser?.vai_tro === 'A04' ? currentUser.id : null,
        ca_ban_ve_id: currentUser?.vai_tro === 'A03' ? activeShift.ca_ban_ve_id : null,
        ho_ten_nguoi_dat: values.ho_ten_nguoi_dat,
        sdt_lien_he: values.sdt_lien_he,
        email: values.email,
        kenh_ban: currentUser?.vai_tro === 'A03' ? 'TAI_QUAY' : 'ONLINE',
        items: cart
      });
      if (!res.success) {
        message.error(`${res.code || res.error_code}: ${res.message}`);
        await handleSelectTrip(selectedTrip);
        return;
      }
      message.success(res.message);
      onHoldCreated(res.data);
      navigate('/checkout');
    } finally {
      setHolding(false);
    }
  };

  const formatStationOption = (s) => {
    const hasKm = s.km_mac_dinh !== undefined && s.km_mac_dinh !== null;
    return hasKm ? `${s.ten_ga} (${s.ma_ga}) – ${s.km_mac_dinh} km` : `${s.ten_ga} (${s.ma_ga})`;
  };

  const selectedSeatIds = cart.filter((i) => i.cho_ngoi_id !== null).map((i) => i.cho_ngoi_id);

  return (
    <div>
      <Title level={4} style={{ marginTop: 0 }}>
        1. Tìm chuyến tàu &amp; Sơ đồ chỗ ngồi động theo chặng
      </Title>

      {currentUser?.vai_tro === 'A03' && shiftChecked && !activeShift && (
        <Alert
          type="warning"
          showIcon
          style={{ marginBottom: 16 }}
          message="Nhân viên quầy chưa có ca bán vé đang mở (DANG_MO)"
          description="Bạn cần mở ca bán vé trước khi đặt giữ chỗ kênh TAI_QUAY."
          action={
            <Button size="small" type="primary" onClick={() => navigate('/counter')}>
              Mở ca ngay
            </Button>
          }
        />
      )}

      <Alert
        type="info"
        showIcon
        style={{ marginBottom: 16 }}
        message="Gợi ý kiểm thử nối chặng khớp dữ liệu mẫu SQL Server"
        description="Trên tàu SE1, Toa 2 (TOA-BnL-01) – Giường 01 đã bán cho 2 vé nối chặng: VE-SE1-001 (Hà Nội → Đà Nẵng) và VE-SE1-002 (Đà Nẵng → Sài Gòn). Bạn có thể chọn giường 02/04/05/06 hoặc kiểm tra giường 01 bị khóa ĐỎ khi tìm Hà Nội → Sài Gòn."
      />

      <Card style={{ marginBottom: 16 }}>
        <Row gutter={[12, 12]} align="bottom">
          <Col xs={24} md={6}>
            <Text strong>Ga đi</Text>
            <Select
              style={{ width: '100%', marginTop: 4 }}
              value={gaDiId}
              onChange={setGaDiId}
              showSearch
              optionFilterProp="label"
              options={stations.map((s) => ({ value: s.id, label: formatStationOption(s) }))}
            />
          </Col>
          <Col xs={24} md={1} style={{ textAlign: 'center' }}>
            <Button
              icon={<SwapOutlined />}
              onClick={() => {
                setGaDiId(gaDenId);
                setGaDenId(gaDiId);
              }}
              title="Đổi chiều ga đi / ga đến"
            />
          </Col>
          <Col xs={24} md={6}>
            <Text strong>Ga đến</Text>
            <Select
              style={{ width: '100%', marginTop: 4 }}
              value={gaDenId}
              onChange={setGaDenId}
              showSearch
              optionFilterProp="label"
              options={stations.map((s) => ({ value: s.id, label: formatStationOption(s) }))}
            />
          </Col>
          <Col xs={24} md={4}>
            <Text strong>Ngày đi</Text>
            <Input
              type="date"
              style={{ width: '100%', marginTop: 4 }}
              value={ngayDi}
              onChange={(e) => setNgayDi(e.target.value)}
            />
          </Col>
          <Col xs={24} md={4}>
            <Text strong>Loại hành trình</Text>
            <div style={{ marginTop: 4 }}>
              <Radio.Group value={tripType} onChange={(e) => setTripType(e.target.value)}>
                <Radio value="ONE_WAY">Một chiều</Radio>
                <Radio value="ROUND_TRIP">Khứ hồi</Radio>
              </Radio.Group>
            </div>
          </Col>
          <Col xs={24} md={3}>
            <Button type="primary" icon={<SearchOutlined />} loading={loadingTrips} onClick={handleSearch} block>
              Tìm chuyến
            </Button>
          </Col>
        </Row>
      </Card>

      <Row gutter={[16, 16]}>
        <Col xs={24} lg={16}>
          <Card title={`Danh sách chuyến tàu phù hợp (${trips.length})`} style={{ marginBottom: 16 }}>
            {trips.length === 0 ? (
              <Empty description="Không có chuyến tàu nào đi qua cặp ga đã chọn" />
            ) : (
              <List
                dataSource={trips}
                renderItem={(trip) => {
                  const isActive = selectedTrip?.id === trip.id;
                  return (
                    <List.Item
                      style={{
                        padding: 12,
                        borderRadius: 8,
                        border: isActive ? '2px solid #1677ff' : '1px solid #f0f0f0',
                        marginBottom: 8,
                        background: isActive ? '#f0f7ff' : '#fff'
                      }}
                      actions={[
                        ...(Array.isArray(trip.lich_trinh) && trip.lich_trinh.length > 0
                          ? [
                              <Button
                                key="schedule"
                                icon={<ClockCircleOutlined />}
                                onClick={() => setScheduleTrip(trip)}
                              >
                                Lịch trình ga
                              </Button>
                            ]
                          : []),
                        <Button key="pick" type={isActive ? 'primary' : 'default'} onClick={() => handleSelectTrip(trip)}>
                          {isActive ? 'Đang xem chỗ' : 'Chọn toa & chỗ'}
                        </Button>
                      ]}
                    >
                      <List.Item.Meta
                        title={
                          <Space wrap>
                            <Tag color="geekblue" style={{ fontSize: 14 }}>
                              {trip.mac_tau}
                            </Tag>
                            <Text strong>{trip.ten_tuyen}</Text>
                            <Tag color="green">{trip.cu_ly_km} km</Tag>
                          </Space>
                        }
                        description={
                          <div style={{ lineHeight: 1.7 }}>
                            <div>
                              {trip.gio_den_ga_di ? (
                                <>
                                  <Text strong style={{ color: '#0958d9' }}>
                                    Tàu đến ga đón: {formatDateTime(trip.gio_den_ga_di)}
                                  </Text>{' '}
                                  <Tag color="gold">Dừng 5 phút</Tag>
                                  {' · '}
                                  <span>Rời ga đón: {formatDateTime(trip.gio_di)}</span>
                                </>
                              ) : (
                                <Text strong style={{ color: '#0958d9' }}>
                                  Xuất phát tại ga đầu: {formatDateTime(trip.gio_di)}
                                </Text>
                              )}
                            </div>
                            <div>
                              Đến ga đích: <Text strong>{formatDateTime(trip.gio_den)}</Text>
                              {trip.gia_thap_nhat !== null && trip.gia_thap_nhat !== undefined ? (
                                <>
                                  {' · Giá từ '}
                                  <Text strong className="nowrap-cell" style={{ color: '#cf1322' }}>
                                    {formatVnd(trip.gia_thap_nhat)}
                                  </Text>
                                </>
                              ) : (
                                <Text type="secondary"> · Bấm &quot;Chọn toa &amp; chỗ&quot; để xem giá từng hạng</Text>
                              )}
                            </div>
                          </div>
                        }
                      />
                    </List.Item>
                  );
                }}
              />
            )}
          </Card>

          {seatData && (
            <Card
              loading={loadingSeats}
              title={`Sơ đồ toa & chỗ ngồi – Tàu ${seatData.trip.mac_tau}`}
              extra={
                <Text type="secondary">
                  {seatData.trip.gio_den_ga_di
                    ? `Đến ga đón: ${formatDateTime(seatData.trip.gio_den_ga_di)} · Rời ga: ${formatDateTime(seatData.trip.gio_di)}`
                    : `Khởi hành: ${formatDateTime(seatData.trip.gio_di)}`}
                </Text>
              }
            >
              <Tabs
                activeKey={activeCoachKey}
                onChange={setActiveCoachKey}
                items={seatData.coaches.map((coach) => {
                  const emptyCount = coach.seats.filter((s) => s.tinh_trang === 'TRONG').length;
                  return {
                    key: String(coach.id),
                    label: (
                      <span>
                        {coach.ma_toa} <Badge count={emptyCount} overflowCount={99} color="#52c41a" />
                      </span>
                    ),
                    children: (
                      <SeatMapGrid
                        coach={coach}
                        selectedSeatIds={selectedSeatIds}
                        onToggleSeat={handleToggleSeat}
                      />
                    )
                  };
                })}
              />
            </Card>
          )}
        </Col>

        <Col xs={24} lg={8}>
          <Card
            title={
              <Space>
                <ShoppingCartOutlined />
                <span>Giỏ vé đang chọn ({cart.length}/6)</span>
              </Space>
            }
            extra={
              <Button size="small" icon={<UserAddOutlined />} onClick={handleAddInfantTicket} disabled={cart.length === 0}>
                + Trẻ &lt; 6t
              </Button>
            }
          >
            {estimatedCart.items.length === 0 && (
              <Empty description="Bấm vào ghế màu xanh trên sơ đồ để thêm vé" />
            )}

            {estimatedCart.items.length > 0 && (
              <>
                <List
                  size="small"
                  dataSource={estimatedCart.items}
                  renderItem={(item) => (
                    <List.Item
                      actions={[
                        <Button
                          key="rm"
                          type="link"
                          danger
                          size="small"
                          onClick={() => setCart((prev) => prev.filter((c) => c.key !== item.key))}
                        >
                          Xóa
                        </Button>
                      ]}
                    >
                      <div style={{ width: '100%' }}>
                        <div style={{ display: 'flex', justifyContent: 'space-between', gap: 8 }}>
                          <Text strong>
                            {item.ten_toa} – Chỗ {item.so_cho}
                          </Text>
                          <Text strong className="nowrap-cell" style={{ color: '#cf1322' }}>
                            {formatVnd(item.gia_du_tinh)}
                          </Text>
                        </div>
                        <Select
                          size="small"
                          style={{ width: '100%', marginTop: 6 }}
                          value={item.doi_tuong_id}
                          disabled={item.cho_ngoi_id === null}
                          onChange={(val) => {
                            if (val === 5) {
                              message.warning('Vé trẻ em < 6 tuổi dùng nút "+ Trẻ < 6t" để không chiếm chỗ riêng');
                              return;
                            }
                            setCart((prev) =>
                              prev.map((c) => (c.key === item.key ? { ...c, doi_tuong_id: val } : c))
                            );
                          }}
                          options={discountGroups
                            .filter((d) => item.cho_ngoi_id === null || d.chiem_cho)
                            .map((d) => ({
                              value: d.id,
                              label: `${d.ten_doi_tuong} (-${d.ty_le_giam}%)`
                            }))}
                        />
                        <Input
                          size="small"
                          style={{ marginTop: 6 }}
                          placeholder="Họ tên hành khách (chụp theo BR08)"
                          value={item.ho_ten_hk}
                          onChange={(e) =>
                            setCart((prev) =>
                              prev.map((c) => (c.key === item.key ? { ...c, ho_ten_hk: e.target.value } : c))
                            )
                          }
                        />
                        <Input
                          size="small"
                          style={{ marginTop: 4 }}
                          placeholder={item.doi_tuong_id === 5 ? 'Ngày sinh YYYY-MM-DD' : 'Số CCCD / Hộ chiếu / Thẻ SV'}
                          value={item.doi_tuong_id === 5 ? item.ngay_sinh_hk || '' : item.so_giay_to || ''}
                          onChange={(e) =>
                            setCart((prev) =>
                              prev.map((c) =>
                                c.key === item.key
                                  ? item.doi_tuong_id === 5
                                    ? { ...c, ngay_sinh_hk: e.target.value }
                                    : { ...c, so_giay_to: e.target.value }
                                  : c
                              )
                            )
                          }
                        />
                      </div>
                    </List.Item>
                  )}
                />

                <Divider style={{ margin: '12px 0' }} />
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
                  <Text strong>Tạm tính:</Text>
                  <Title level={4} className="nowrap-cell" style={{ margin: 0, color: '#cf1322' }}>
                    {formatVnd(estimatedCart.total)}
                  </Title>
                </div>
              </>
            )}

            {/* Luôn gắn bookerForm vào DOM để không phát sinh cảnh báo useForm chưa kết nối */}
            <div style={{ display: estimatedCart.items.length > 0 ? 'block' : 'none' }}>
              <Form form={bookerForm} layout="vertical" size="small">
                <Form.Item
                  label="Họ tên người đặt"
                  name="ho_ten_nguoi_dat"
                  rules={[{ required: true, message: 'Nhập họ tên người đặt' }]}
                >
                  <Input placeholder="Nguyễn Văn A" />
                </Form.Item>
                <Form.Item
                  label="SĐT liên hệ"
                  name="sdt_lien_he"
                  rules={[{ required: true, pattern: /^0\d{9}$/, message: 'Nhập SĐT 10 số bắt đầu bằng 0' }]}
                >
                  <Input placeholder="0987654321" />
                </Form.Item>
                <Form.Item label="Email nhận vé" name="email">
                  <Input placeholder="email@example.com" />
                </Form.Item>
              </Form>

              <Button type="primary" size="large" block loading={holding} onClick={handleHoldSeats}>
                Giữ chỗ 10 phút &amp; Sang thanh toán
              </Button>
            </div>
          </Card>
        </Col>
      </Row>

      <Modal
        title={
          scheduleTrip
            ? `Lịch trình chi tiết các ga – Tàu ${scheduleTrip.mac_tau} (${scheduleTrip.ten_tuyen})`
            : 'Lịch trình ga'
        }
        open={Boolean(scheduleTrip)}
        onCancel={() => setScheduleTrip(null)}
        footer={[
          <Button key="close" type="primary" onClick={() => setScheduleTrip(null)}>
            Đóng
          </Button>
        ]}
        width={760}
      >
        <Table
          rowKey="thu_tu_dung"
          size="small"
          pagination={false}
          dataSource={scheduleTrip?.lich_trinh || []}
          columns={[
            { title: 'STT', dataIndex: 'thu_tu_dung', width: 55 },
            {
              title: 'Ga dừng',
              key: 'ga',
              render: (_, r) => {
                const isBoard = r.thu_tu_dung === scheduleTrip?.thu_tu_ga_di;
                const isAlight = r.thu_tu_dung === scheduleTrip?.thu_tu_ga_den;
                return (
                  <Space>
                    <Text strong={isBoard || isAlight}>
                      {r.ten_ga} ({r.ma_ga})
                    </Text>
                    {isBoard && <Tag color="blue">Ga đón của bạn</Tag>}
                    {isAlight && <Tag color="green">Ga xuống của bạn</Tag>}
                  </Space>
                );
              }
            },
            { title: 'Cự ly (km)', dataIndex: 'km_tich_luy', align: 'right', width: 100 },
            {
              title: 'Giờ tàu đến ga',
              dataIndex: 'gio_den',
              render: (v) => (v ? formatDateTime(v) : <Text type="secondary">Ga xuất phát</Text>)
            },
            {
              title: 'Giờ tàu rời ga',
              dataIndex: 'gio_di',
              render: (v) => (v ? formatDateTime(v) : <Text type="secondary">Ga cuối</Text>)
            }
          ]}
        />
      </Modal>
    </div>
  );
}
