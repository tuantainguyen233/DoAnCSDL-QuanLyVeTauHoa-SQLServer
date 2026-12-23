import { useEffect, useState } from 'react';
import {
  App,
  Button,
  Card,
  Col,
  Descriptions,
  Divider,
  Input,
  InputNumber,
  Result,
  Row,
  Select,
  Space,
  Table,
  Tag,
  Typography
} from 'antd';
import { CheckSquareOutlined, LockOutlined, SearchOutlined, SwapOutlined, UnlockOutlined } from '@ant-design/icons';
import { useNavigate } from 'react-router-dom';
import { apiService } from '../services/api';
import { COACHES } from '../data/mockData';
import { formatDateTime, formatVnd } from '../utils/format';

const { Title, Text } = Typography;

export default function CounterShiftPage({ currentUser }) {
  const { message } = App.useApp();
  const navigate = useNavigate();
  const hasAccess = currentUser?.vai_tro === 'A03';
  const isCounterStaff = currentUser?.vai_tro === 'A03';
  const [shifts, setShifts] = useState([]);
  const [stations, setStations] = useState([]);
  const [selectedStationId, setSelectedStationId] = useState(currentUser?.ga_cong_tac_id || 1);
  const [tickets, setTickets] = useState([]);
  const [tienDauCa, setTienDauCa] = useState(5000000);
  const [tienKiemDem, setTienKiemDem] = useState(0);
  const [checkinCode, setCheckinCode] = useState('VE-SE1-001');
  const [exchangeSearchCode, setExchangeSearchCode] = useState('');
  const [exchangeTicketId, setExchangeTicketId] = useState(null);
  const [dynamicSeatOptions, setDynamicSeatOptions] = useState([]);
  const [newSeatId, setNewSeatId] = useState(8);

  const loadData = async (maVeFilter) => {
    const [sRes, oRes, stRes] = await Promise.all([
      apiService.getShifts(),
      apiService.getMyOrders({ ma_ve: maVeFilter || undefined }),
      apiService.getStations()
    ]);
    if (sRes.success) {
      setShifts(sRes.data);
      const openShift = sRes.data.find((s) => s.trang_thai === 'DANG_MO');
      if (openShift) {
        setTienKiemDem(Number(openShift.tien_mat_du_kien ?? openShift.tien_dau_ca ?? 0));
      }
    }
    if (stRes.success) setStations(stRes.data.stations || []);
    if (oRes.success) {
      setTickets(oRes.data.tickets);
      const validTickets = oRes.data.tickets.filter((t) => t.trang_thai === 'DA_XUAT');
      setExchangeTicketId((prev) => {
        if (prev && validTickets.some((t) => t.id === prev)) return prev;
        return validTickets[0]?.id ?? null;
      });
    }
  };

  useEffect(() => {
    if (hasAccess) {
      loadData();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [hasAccess]);

  useEffect(() => {
    const ticket = tickets.find((t) => t.id === exchangeTicketId);
    if (!ticket || !ticket.chuyen_tau_id || !ticket.ga_di_id || !ticket.ga_den_id) {
      setDynamicSeatOptions([]);
      return;
    }
    apiService
      .getTripSeats(ticket.chuyen_tau_id, {
        ga_di_id: ticket.ga_di_id,
        ga_den_id: ticket.ga_den_id
      })
      .then((res) => {
        if (!res.success || !res.data?.coaches) return;
        const opts = res.data.coaches.flatMap((c) =>
          (c.seats || [])
            .filter((s) => s.tinh_trang === 'TRONG')
            .map((s) => ({
              value: s.id,
              label: `${c.ma_toa} – Chỗ ${s.so_cho}${s.tang_giuong ? ` (Tầng ${s.tang_giuong})` : ''}`
            }))
        );
        setDynamicSeatOptions(opts);
        if (opts.length > 0 && !opts.some((o) => o.value === newSeatId)) {
          setNewSeatId(opts[0].value);
        }
      });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [exchangeTicketId, tickets]);

  if (!hasAccess) {
    return (
      <Card>
        <Result
          status="403"
          title="403 – Không có quyền truy cập Quầy & Ca bán vé"
          subTitle={`Tài khoản hiện tại (${currentUser?.ho_ten}) không phải Nhân viên bán & soát vé (A03). Hành khách và các vai trò khác không được mở/đóng ca, đổi vé hoặc soát vé.`}
          extra={
            <Button type="primary" onClick={() => navigate('/')}>
              Quay lại Tìm chuyến &amp; Đặt vé
            </Button>
          }
        />
      </Card>
    );
  }

  const activeShift =
    shifts.find((s) => s.trang_thai === 'DANG_MO' && (!isCounterStaff || Number(s.nhan_vien_id) === Number(currentUser?.id))) ||
    shifts.find((s) => s.trang_thai === 'DANG_MO');

  const handleOpenShift = async () => {
    const res = await apiService.openShift({
      nhan_vien_id: currentUser.id,
      ga_id: selectedStationId || currentUser?.ga_cong_tac_id || 1,
      tien_dau_ca: tienDauCa,
      actor_role: currentUser?.vai_tro
    });
    if (!res.success) {
      message.error(`${res.code || res.error_code}: ${res.message}`);
      return;
    }
    message.success(res.message);
    await loadData();
  };

  const handleCloseShift = async () => {
    if (!activeShift) return;
    const res = await apiService.closeShift({
      ca_ban_ve_id: activeShift.ca_ban_ve_id || activeShift.id,
      tien_kiem_dem: tienKiemDem,
      actor_role: currentUser?.vai_tro
    });
    if (!res.success) {
      message.error(`${res.code || res.error_code}: ${res.message}`);
      return;
    }
    message.success(`${res.message} — Chênh lệch: ${formatVnd(res.data.shift.chenh_lech)}`);
    await loadData();
  };

  const handleCheckin = async () => {
    if (!checkinCode.trim()) return;
    const res = await apiService.checkinTicket({ ma_ve: checkinCode.trim(), actor_role: currentUser?.vai_tro });
    if (!res.success) {
      message.error(`${res.code || res.error_code}: ${res.message}`);
      return;
    }
    message.success(res.message);
    // Reset vé đang chọn đổi để tránh bấm nhầm đổi vé vừa chuyển sang DA_SOAT
    setExchangeTicketId(null);
    await loadData(exchangeSearchCode);
  };

  const handleExchange = async () => {
    if (!exchangeTicketId || !newSeatId) {
      message.warning('Vui lòng chọn vé cần đổi và chỗ mới');
      return;
    }
    const oldTicket = tickets.find((t) => t.id === exchangeTicketId);
    const res = await apiService.exchangeTicket({
      ve_cu_id: exchangeTicketId,
      chuyen_tau_moi_id: oldTicket?.chuyen_tau_id,
      cho_ngoi_moi_id: newSeatId,
      ga_di_moi_id: oldTicket?.ga_di_id,
      ga_den_moi_id: oldTicket?.ga_den_id,
      ca_ban_ve_id: activeShift?.ca_ban_ve_id || activeShift?.id || null,
      actor_role: currentUser?.vai_tro,
      actor_id: currentUser?.id
    });
    if (!res.success) {
      message.error(`${res.code || res.error_code}: ${res.message}`);
      return;
    }
    message.success(`${res.message} — Chênh lệch: ${formatVnd(res.data.tien_chenh_lech)}`);
    setExchangeTicketId(null);
    await loadData(exchangeSearchCode);
  };

  const fallbackSeatOptions = COACHES.flatMap((c) =>
    c.seats
      .filter((s) => s.trang_thai === 'HOAT_DONG')
      .map((s) => ({
        value: s.id,
        label: `${c.ma_toa} – Chỗ ${s.so_cho}${s.tang_giuong ? ` (Tầng ${s.tang_giuong})` : ''}`
      }))
  );
  const seatOptions = dynamicSeatOptions.length > 0 ? dynamicSeatOptions : fallbackSeatOptions;

  return (
    <div>
      <Title level={4} style={{ marginTop: 0 }}>
        4. Quầy bán / Đổi / Soát vé &amp; Ca bán vé (A03)
      </Title>

      <Row gutter={[16, 16]}>
        <Col xs={24} lg={12}>
          <Card title="Quản lý Ca bán vé & Đối soát tiền mặt (UC16 / BR14)">
            {activeShift ? (
              <>
                <Descriptions size="small" bordered column={1}>
                  <Descriptions.Item label="Mã ca">
                    #{activeShift.ca_ban_ve_id || activeShift.id} – <Tag color="green">DANG_MO</Tag>
                  </Descriptions.Item>
                  <Descriptions.Item label="Nhân viên">
                    {activeShift.ten_nhan_vien} ({activeShift.ten_ga})
                  </Descriptions.Item>
                  <Descriptions.Item label="Mở ca lúc">{formatDateTime(activeShift.mo_ca_luc)}</Descriptions.Item>
                  <Descriptions.Item label="Tiền đầu ca">{formatVnd(activeShift.tien_dau_ca)}</Descriptions.Item>
                  <Descriptions.Item label="Thu tiền mặt trong ca">{formatVnd(activeShift.tien_thu_tien_mat)}</Descriptions.Item>
                  <Descriptions.Item label="Chênh lệch đổi vé">{formatVnd(activeShift.chenh_lech_doi_ve)}</Descriptions.Item>
                  <Descriptions.Item label="Hoàn tiền mặt trong ca">{formatVnd(activeShift.tien_hoan_tien_mat)}</Descriptions.Item>
                  <Descriptions.Item label="Tiền mặt dự kiến trong két">
                    <Text strong style={{ color: '#0958d9' }}>
                      {formatVnd(activeShift.tien_mat_du_kien)}
                    </Text>
                  </Descriptions.Item>
                </Descriptions>
                <Divider />
                <Space wrap>
                  <Text>Tiền kiểm đếm thực tế:</Text>
                  <InputNumber
                    style={{ width: 180 }}
                    step={50000}
                    min={0}
                    value={tienKiemDem}
                    onChange={(v) => setTienKiemDem(v || 0)}
                    formatter={(v) => `${v}`.replace(/\B(?=(\d{3})+(?!\d))/g, '.')}
                    parser={(v) => Number((v || '').replace(/\./g, ''))}
                  />
                  <Button type="primary" danger icon={<LockOutlined />} onClick={handleCloseShift}>
                    Đóng ca &amp; Đối soát
                  </Button>
                  <Button onClick={handleOpenShift}>Test T13: Mở ca thứ 2</Button>
                </Space>
              </>
            ) : (
              <Space wrap>
                <Select
                  style={{ width: 190 }}
                  value={selectedStationId}
                  onChange={setSelectedStationId}
                  options={stations.map((s) => ({ value: s.id, label: `${s.ten_ga} (${s.ma_ga})` }))}
                />
                <Text>Tiền đầu ca:</Text>
                <InputNumber
                  style={{ width: 160 }}
                  step={100000}
                  min={0}
                  value={tienDauCa}
                  onChange={(v) => setTienDauCa(v || 0)}
                  formatter={(v) => `${v}`.replace(/\B(?=(\d{3})+(?!\d))/g, '.')}
                  parser={(v) => Number((v || '').replace(/\./g, ''))}
                />
                <Button type="primary" icon={<UnlockOutlined />} onClick={handleOpenShift}>
                  Mở ca bán vé mới
                </Button>
              </Space>
            )}
          </Card>
        </Col>

        <Col xs={24} lg={12}>
          <Card title="Soát vé lên tàu (UC15 / T12)" style={{ marginBottom: 16 }}>
            <Space wrap style={{ width: '100%' }}>
              <Input
                placeholder="Nhập hoặc quét mã vé (VD: VE-SE1-001)"
                value={checkinCode}
                onChange={(e) => setCheckinCode(e.target.value)}
                style={{ width: 250 }}
              />
              <Button type="primary" icon={<CheckSquareOutlined />} onClick={handleCheckin}>
                Xác nhận soát vé (DA_SOAT)
              </Button>
            </Space>
          </Card>

          <Card title="Đổi chỗ / Đổi vé nguyên tử (UC14 / T11)">
            <Space direction="vertical" style={{ width: '100%' }}>
              <Space wrap style={{ width: '100%' }}>
                <Input
                  placeholder="Tìm mã vé cần đổi (VD: VE-SE1-001)"
                  value={exchangeSearchCode}
                  onChange={(e) => setExchangeSearchCode(e.target.value)}
                  style={{ width: 250 }}
                />
                <Button icon={<SearchOutlined />} onClick={() => loadData(exchangeSearchCode)}>
                  Tìm vé
                </Button>
              </Space>
              <Select
                style={{ width: '100%' }}
                placeholder="Chọn vé cần đổi (DA_XUAT)"
                value={exchangeTicketId}
                onChange={setExchangeTicketId}
                allowClear
                options={tickets
                  .filter((t) => t.trang_thai === 'DA_XUAT')
                  .map((t) => ({
                    value: t.id,
                    label: `${t.ma_ve} | ${t.ten_toa} - ${t.so_cho} | ${t.ten_ga_di} → ${t.ten_ga_den}`
                  }))}
              />
              <Select
                style={{ width: '100%' }}
                showSearch
                optionFilterProp="label"
                placeholder="Chọn chỗ ngồi mới"
                value={newSeatId}
                onChange={setNewSeatId}
                options={seatOptions}
              />
              <Button type="primary" icon={<SwapOutlined />} onClick={handleExchange} disabled={!exchangeTicketId}>
                Thực hiện đổi vé (Transaction ACID)
              </Button>
            </Space>
          </Card>
        </Col>
      </Row>

      <Card title="Lịch sử ca bán vé" style={{ marginTop: 16 }}>
        <Table
          rowKey="ca_ban_ve_id"
          size="small"
          dataSource={shifts}
          pagination={{ pageSize: 10 }}
          scroll={{ x: 860 }}
          columns={[
            { title: 'Ca #', dataIndex: 'ca_ban_ve_id', key: 'ca_ban_ve_id', className: 'nowrap-cell' },
            { title: 'Nhân viên', dataIndex: 'ten_nhan_vien', key: 'ten_nhan_vien', className: 'nowrap-cell' },
            { title: 'Ga', dataIndex: 'ma_ga', key: 'ma_ga', className: 'nowrap-cell' },
            { title: 'Mở ca', dataIndex: 'mo_ca_luc', key: 'mo', render: formatDateTime, className: 'nowrap-cell' },
            { title: 'Đóng ca', dataIndex: 'dong_ca_luc', key: 'dong', render: formatDateTime, className: 'nowrap-cell' },
            { title: 'Tiền đầu ca', dataIndex: 'tien_dau_ca', key: 'dau', align: 'right', render: formatVnd, className: 'nowrap-cell' },
            { title: 'Dự kiến', dataIndex: 'tien_mat_du_kien', key: 'dk', align: 'right', render: formatVnd, className: 'nowrap-cell' },
            {
              title: 'Kiểm đếm',
              dataIndex: 'tien_kiem_dem',
              key: 'kd',
              align: 'right',
              className: 'nowrap-cell',
              render: (v) => (v !== null ? formatVnd(v) : '—')
            },
            {
              title: 'Chênh lệch',
              dataIndex: 'chenh_lech',
              key: 'cl',
              align: 'right',
              className: 'nowrap-cell',
              render: (v) => (v !== null ? formatVnd(v) : '—')
            },
            {
              title: 'Trạng thái',
              dataIndex: 'trang_thai',
              key: 'st',
              className: 'nowrap-cell',
              render: (v) => <Tag color={v === 'DANG_MO' ? 'green' : 'default'}>{v}</Tag>
            }
          ]}
        />
      </Card>
    </div>
  );
}
