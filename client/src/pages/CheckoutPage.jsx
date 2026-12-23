import { useCallback, useEffect, useState } from 'react';
import {
  Alert,
  App,
  Button,
  Card,
  Col,
  Descriptions,
  Divider,
  Empty,
  Input,
  Radio,
  Result,
  Row,
  Select,
  Space,
  Table,
  Tag,
  Typography
} from 'antd';
import { CheckCircleOutlined, CreditCardOutlined, QrcodeOutlined, SwapOutlined, WalletOutlined } from '@ant-design/icons';
import { useNavigate } from 'react-router-dom';
import CountdownTimer from '../components/CountdownTimer';
import { DOCUMENT_TYPES } from '../data/mockData';
import { apiService } from '../services/api';
import { formatVnd } from '../utils/format';

const { Title, Text } = Typography;

export default function CheckoutPage({ activeHold, currentUser, onPaymentSuccess }) {
  const { message } = App.useApp();
  const navigate = useNavigate();
  const [expired, setExpired] = useState(false);
  const [paymentMethod, setPaymentMethod] = useState(currentUser?.vai_tro === 'A03' ? 'TIEN_MAT' : 'VIETQR');
  const [requestKey] = useState(() => `req-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`);
  const [passengerEdits, setPassengerEdits] = useState({});
  const [paying, setPaying] = useState(false);
  const [paidResult, setPaidResult] = useState(null);
  const [activeShift, setActiveShift] = useState(null);
  const [shiftChecked, setShiftChecked] = useState(false);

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

  const handleExpire = useCallback(() => {
    setExpired(true);
  }, []);

  if (!activeHold && !paidResult) {
    return (
      <Card>
        <Empty description="Chưa có đơn giữ chỗ nào đang chờ thanh toán">
          <Button type="primary" onClick={() => navigate('/')}>
            Quay lại Tìm chuyến &amp; Chọn ghế
          </Button>
        </Empty>
      </Card>
    );
  }

  if (paidResult) {
    return (
      <Card>
        <Result
          status="success"
          title="Thanh toán thành công & Đã xuất vé điện tử!"
          subTitle={`Mã đơn: ${paidResult.order.ma_don} | Tổng tiền: ${formatVnd(paidResult.order.tong_tien)} | request_key: ${paidResult.order.request_key}`}
          extra={[
            <Button type="primary" key="tickets" onClick={() => navigate('/my-tickets')}>
              Xem Vé của tôi
            </Button>,
            <Button key="home" onClick={() => navigate('/')}>
              Đặt chuyến khác
            </Button>
          ]}
        />
      </Card>
    );
  }

  const { order, tickets } = activeHold;
  const resolvedShiftId = currentUser?.vai_tro === 'A03' ? (order.ca_ban_ve_id || activeShift?.ca_ban_ve_id || null) : null;

  const handlePay = async (overrideRequestKey) => {
    if (currentUser?.vai_tro === 'A03' && !resolvedShiftId) {
      message.warning('Bạn chưa mở ca bán vé. Vui lòng vào mục "4. Quầy & Ca" để mở ca trước khi xác nhận thanh toán.');
      return;
    }
    setPaying(true);
    try {
      const items_passenger_info = tickets.map((t) => ({
        ticket_id: t.ve_id || t.id,
        ho_ten_hk: passengerEdits[t.id]?.ho_ten_hk ?? (t.ho_ten_hk || `Hành khách ${t.so_cho}`),
        loai_giay_to: passengerEdits[t.id]?.loai_giay_to || t.loai_giay_to || 'CCCD',
        so_giay_to: passengerEdits[t.id]?.so_giay_to ?? (t.so_giay_to || '001204009999'),
        ngay_sinh_hk: passengerEdits[t.id]?.ngay_sinh_hk ?? (t.ngay_sinh_hk || null)
      }));
      const res = await apiService.confirmPayment({
        don_dat_ve_id: order.don_dat_ve_id || order.id,
        ma_don: order.ma_don,
        tong_tien: order.tong_tien,
        phuong_thuc: paymentMethod,
        request_key: overrideRequestKey || requestKey,
        ca_ban_ve_id: resolvedShiftId,
        items_passenger_info
      });
      if (!res.success) {
        message.error(`${res.code || res.error_code}: ${res.message}`);
        return;
      }
      message.success(res.message);
      setPaidResult(res.data);
      onPaymentSuccess();
    } finally {
      setPaying(false);
    }
  };

  const columns = [
    {
      title: 'Mã vé',
      dataIndex: 'ma_ve',
      key: 'ma_ve',
      className: 'nowrap-cell',
      render: (v) => (
        <Text code className="nowrap-cell">
          {v}
        </Text>
      )
    },
    { title: 'Toa / Chỗ', key: 'seat', render: (_, r) => `${r.ten_toa} – ${r.so_cho}` },
    { title: 'Đối tượng', dataIndex: 'ten_doi_tuong', key: 'ten_doi_tuong' },
    {
      title: 'Họ tên hành khách',
      key: 'hk',
      render: (_, r) => (
        <Input
          size="small"
          placeholder="Nhập họ tên hành khách"
          value={passengerEdits[r.id]?.ho_ten_hk ?? r.ho_ten_hk ?? ''}
          onChange={(e) =>
            setPassengerEdits((prev) => ({
              ...prev,
              [r.id]: { ...prev[r.id], ho_ten_hk: e.target.value }
            }))
          }
        />
      )
    },
    {
      title: 'Loại giấy tờ',
      key: 'docType',
      width: 140,
      render: (_, r) => (
        <Select
          size="small"
          style={{ width: '100%' }}
          value={passengerEdits[r.id]?.loai_giay_to ?? r.loai_giay_to ?? 'CCCD'}
          onChange={(val) =>
            setPassengerEdits((prev) => ({
              ...prev,
              [r.id]: { ...prev[r.id], loai_giay_to: val }
            }))
          }
          options={DOCUMENT_TYPES}
        />
      )
    },
    {
      title: 'Số giấy tờ / Ngày sinh',
      key: 'doc',
      render: (_, r) => (
        <Space direction="vertical" size={4} style={{ width: '100%' }}>
          <Input
            size="small"
            placeholder={r.doi_tuong_id === 5 ? 'Số giấy khai sinh' : 'Số CCCD / Hộ chiếu / Thẻ SV'}
            value={passengerEdits[r.id]?.so_giay_to ?? r.so_giay_to ?? ''}
            onChange={(e) =>
              setPassengerEdits((prev) => ({
                ...prev,
                [r.id]: { ...prev[r.id], so_giay_to: e.target.value }
              }))
            }
          />
          {r.doi_tuong_id === 5 && (
            <Input
              size="small"
              placeholder="Ngày sinh (YYYY-MM-DD)"
              value={passengerEdits[r.id]?.ngay_sinh_hk ?? r.ngay_sinh_hk ?? ''}
              onChange={(e) =>
                setPassengerEdits((prev) => ({
                  ...prev,
                  [r.id]: { ...prev[r.id], ngay_sinh_hk: e.target.value }
                }))
              }
            />
          )}
        </Space>
      )
    },
    {
      title: 'Giá vé',
      dataIndex: 'gia_ve',
      key: 'gia_ve',
      align: 'right',
      className: 'nowrap-cell',
      render: (v) => (
        <Text strong className="nowrap-cell">
          {formatVnd(v)}
        </Text>
      )
    }
  ];

  return (
    <div>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16, flexWrap: 'wrap', gap: 12 }}>
        <Title level={4} style={{ margin: 0 }}>
          2. Giỏ vé giữ chỗ &amp; Thanh toán
        </Title>
        <CountdownTimer expiresAt={order.het_han_luc} onExpire={handleExpire} />
      </div>

      {currentUser?.vai_tro === 'A03' && shiftChecked && !resolvedShiftId && (
        <Alert
          type="warning"
          showIcon
          style={{ marginBottom: 16 }}
          message="Chưa tìm thấy ca bán vé đang mở cho nhân viên quầy"
          description="Vui lòng mở ca tại màn 4. Quầy & Ca trước khi xác nhận thanh toán tại quầy."
          action={
            <Button size="small" type="primary" onClick={() => navigate('/counter')}>
              Mở ca ngay
            </Button>
          }
        />
      )}

      {expired && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Đã hết thời hạn giữ chỗ 10 phút (T06)"
          description="Nút thanh toán đã bị vô hiệu hóa trên giao diện. Nếu vẫn gửi request xuống SQL Server, sp_xac_nhan_thanh_toan sẽ trả về ERR_HET_HAN_TTL và giải phóng chỗ."
        />
      )}

      <Row gutter={[16, 16]}>
        <Col xs={24} lg={16}>
          <Card title={`Chi tiết đơn ${order.ma_don}`}>
            <Descriptions size="small" column={2} style={{ marginBottom: 16 }}>
              <Descriptions.Item label="Người đặt">{order.ho_ten_nguoi_dat}</Descriptions.Item>
              <Descriptions.Item label="SĐT liên hệ">{order.sdt_lien_he}</Descriptions.Item>
              <Descriptions.Item label="Kênh bán">
                <Tag color="blue">{order.kenh_ban}</Tag>
              </Descriptions.Item>
              <Descriptions.Item label="Idempotency Key">
                <Text code>{requestKey}</Text>
              </Descriptions.Item>
            </Descriptions>
            <Table
              rowKey={(r) => r.ve_id || r.id}
              size="small"
              pagination={false}
              dataSource={tickets}
              columns={columns}
              scroll={{ x: 760 }}
            />
          </Card>
        </Col>

        <Col xs={24} lg={8}>
          <Card title="Phương thức thanh toán">
            <Radio.Group
              value={paymentMethod}
              onChange={(e) => setPaymentMethod(e.target.value)}
              style={{ display: 'flex', flexDirection: 'column', gap: 10 }}
            >
              <Radio value="VIETQR">
                <Space>
                  <QrcodeOutlined /> Thanh toán VietQR (Mô phỏng)
                </Space>
              </Radio>
              <Radio value="CHUYEN_KHOAN">
                <Space>
                  <SwapOutlined /> Chuyển khoản ngân hàng
                </Space>
              </Radio>
              <Radio value="THE_NGAN_HANG">
                <Space>
                  <CreditCardOutlined /> Thẻ ngân hàng
                </Space>
              </Radio>
              <Radio value="TIEN_MAT">
                <Space>
                  <WalletOutlined /> Tiền mặt tại quầy ga (A03)
                </Space>
              </Radio>
            </Radio.Group>

            {paymentMethod === 'VIETQR' && (
              <div
                style={{
                  marginTop: 16,
                  padding: 16,
                  border: '1px dashed #1677ff',
                  borderRadius: 8,
                  textAlign: 'center',
                  background: '#f0f7ff'
                }}
              >
                <QrcodeOutlined style={{ fontSize: 84, color: '#003a70' }} />
                <div style={{ marginTop: 8, fontWeight: 600 }}>VietQR Mô phỏng – ĐSVN</div>
                <Text type="secondary">Nội dung CK: {order.ma_don}</Text>
              </div>
            )}

            <Divider />
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
              <Text strong>Tổng thanh toán:</Text>
              <Title level={4} className="nowrap-cell" style={{ margin: 0, color: '#cf1322' }}>
                {formatVnd(order.tong_tien)}
              </Title>
            </div>

            <Space direction="vertical" style={{ width: '100%' }}>
              <Button
                type="primary"
                size="large"
                icon={<CheckCircleOutlined />}
                block
                disabled={expired}
                loading={paying}
                onClick={() => handlePay()}
              >
                Xác nhận đã thanh toán
              </Button>
              <Button
                size="small"
                block
                className="wrap-btn"
                onClick={() => handlePay('REQ-SEED-001')}
              >
                Test T07: Gửi trùng request_key (REQ-SEED-001)
              </Button>
            </Space>
          </Card>
        </Col>
      </Row>
    </div>
  );
}
