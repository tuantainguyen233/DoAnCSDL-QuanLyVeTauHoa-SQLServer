import { useEffect, useState } from 'react';
import {
  Alert,
  Button,
  Card,
  Input,
  Modal,
  Popconfirm,
  Space,
  Table,
  Tag,
  Typography,
  message
} from 'antd';
import { RollbackOutlined, SearchOutlined } from '@ant-design/icons';
import { apiService } from '../services/api';
import { formatVnd } from '../utils/format';

const { Title, Text } = Typography;

const TICKET_STATUS_COLOR = {
  GIU_CHO: 'gold',
  DA_XUAT: 'green',
  DA_SOAT: 'blue',
  DA_HUY: 'red',
  DA_DOI: 'purple',
  HET_HAN: 'default'
};

export default function MyTicketsPage({ currentUser }) {
  const isStaff = currentUser?.vai_tro === 'A01' || currentUser?.vai_tro === 'A03';
  const [tickets, setTickets] = useState([]);
  const [loading, setLoading] = useState(false);
  const [keyword, setKeyword] = useState('');
  const [phoneKeyword, setPhoneKeyword] = useState('');
  const [refundReason, setRefundReason] = useState('Thay đổi kế hoạch cá nhân');
  const [refundModalTicket, setRefundModalTicket] = useState(null);

  const loadOrders = async (maVe, sdt) => {
    setLoading(true);
    try {
      const res = await apiService.getMyOrders({
        ma_ve: maVe,
        sdt_lien_he: isStaff ? sdt : undefined,
        actor_id: currentUser?.id,
        actor_role: currentUser?.vai_tro
      });
      if (res.success) {
        setTickets(res.data.tickets);
      } else {
        message.error(res.message);
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadOrders(keyword, phoneKeyword);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [currentUser?.id, currentUser?.vai_tro]);

  const handleConfirmRefund = async () => {
    if (!refundModalTicket) return;
    const res = await apiService.refundTicket({
      ve_id: refundModalTicket.id,
      ly_do: refundReason,
      ca_ban_ve_id: currentUser?.vai_tro === 'A03' ? 1 : null,
      actor_id: currentUser?.id
    });
    if (!res.success) {
      message.error(`${res.error_code}: ${res.message}`);
      return;
    }
    message.success(`${res.message} — Hoàn trả ${formatVnd(res.data.tien_hoan_tra)}`);
    setRefundModalTicket(null);
    loadOrders(keyword, phoneKeyword);
  };

  const columns = [
    { title: 'Mã vé', dataIndex: 'ma_ve', key: 'ma_ve', render: (v) => <Text code>{v}</Text> },
    { title: 'Mác tàu', dataIndex: 'mac_tau', key: 'mac_tau', render: (v) => <Tag color="geekblue">{v}</Tag> },
    {
      title: 'Chặng đi → đến',
      key: 'route',
      render: (_, r) => `${r.ten_ga_di} → ${r.ten_ga_den}`
    },
    { title: 'Toa / Chỗ', key: 'seat', render: (_, r) => `${r.ten_toa} (${r.so_cho})` },
    { title: 'Hành khách', dataIndex: 'ho_ten_hk', key: 'ho_ten_hk' },
    { title: 'Đối tượng', dataIndex: 'ten_doi_tuong', key: 'ten_doi_tuong' },
    {
      title: 'Giá vé',
      dataIndex: 'gia_ve',
      key: 'gia_ve',
      align: 'right',
      render: (v) => <Text strong>{formatVnd(v)}</Text>
    },
    {
      title: 'Trạng thái',
      dataIndex: 'trang_thai',
      key: 'trang_thai',
      render: (st) => <Tag color={TICKET_STATUS_COLOR[st] || 'default'}>{st}</Tag>
    },
    {
      title: 'Thao tác',
      key: 'action',
      render: (_, r) => (
        <Button
          size="small"
          danger
          icon={<RollbackOutlined />}
          disabled={r.trang_thai !== 'DA_XUAT'}
          onClick={() => setRefundModalTicket(r)}
        >
          Hoàn vé
        </Button>
      )
    }
  ];

  return (
    <div>
      <Title level={4} style={{ marginTop: 0 }}>
        {isStaff ? '3. Tra cứu & Quản lý vé khách hàng' : '3. Vé của tôi & Hoàn / Trả vé trực tuyến'}
      </Title>

      <Alert
        type="info"
        showIcon
        style={{ marginBottom: 16 }}
        message={isStaff ? 'Chế độ Nhân viên / Quản trị (UC12 & UC13)' : 'Quy tắc hoàn vé (BR11 & BR09)'}
        description={
          isStaff
            ? 'Bạn đang tra cứu toàn bộ vé trên hệ thống theo mã vé hoặc SĐT người đặt, và có thể hỗ trợ hoàn vé cho khách theo luật 24h (10%) / 4h (20%).'
            : 'Bạn chỉ xem được các vé thuộc đơn của chính mình. Trước giờ tàu rời ga đi ≥ 24h: phí 10%; từ 4h đến < 24h: phí 20%; dưới 4h hoặc vé đã soát (DA_SOAT): từ chối. Không được hoàn vé người lớn cuối cùng nếu đơn còn trẻ em < 6 tuổi.'
        }
      />

      <Card style={{ marginBottom: 16 }}>
        <Space wrap>
          <Input
            placeholder="Tìm theo mã vé (VD: VE-SE1-001)"
            value={keyword}
            onChange={(e) => setKeyword(e.target.value)}
            style={{ width: 260 }}
            allowClear
          />
          {isStaff && (
            <Input
              placeholder="SĐT người đặt (VD: 0912345678)"
              value={phoneKeyword}
              onChange={(e) => setPhoneKeyword(e.target.value)}
              style={{ width: 220 }}
              allowClear
            />
          )}
          <Button type="primary" icon={<SearchOutlined />} onClick={() => loadOrders(keyword, phoneKeyword)}>
            Tra cứu
          </Button>
        </Space>
      </Card>

      <Card>
        <Table rowKey="id" loading={loading} dataSource={tickets} columns={columns} scroll={{ x: 900 }} />
      </Card>

      <Modal
        title={`Xác nhận hoàn vé ${refundModalTicket?.ma_ve || ''}`}
        open={Boolean(refundModalTicket)}
        onCancel={() => setRefundModalTicket(null)}
        footer={[
          <Button key="cancel" onClick={() => setRefundModalTicket(null)}>
            Hủy
          </Button>,
          <Popconfirm
            key="ok"
            title="Hoàn vé sẽ giải phóng chỗ ngay lập tức, bạn chắc chắn?"
            onConfirm={handleConfirmRefund}
          >
            <Button type="primary" danger>
              Xác nhận hoàn vé
            </Button>
          </Popconfirm>
        ]}
      >
        <p>
          Chặng: <strong>{refundModalTicket?.ten_ga_di} → {refundModalTicket?.ten_ga_den}</strong> | Giá vé:{' '}
          <strong>{formatVnd(refundModalTicket?.gia_ve)}</strong>
        </p>
        <Text>Lý do hoàn vé:</Text>
        <Input.TextArea
          rows={3}
          style={{ marginTop: 6 }}
          value={refundReason}
          onChange={(e) => setRefundReason(e.target.value)}
        />
      </Modal>
    </div>
  );
}
