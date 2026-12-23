import { useEffect, useMemo, useState } from 'react';
import {
  Alert,
  App,
  Button,
  Card,
  Descriptions,
  Input,
  Modal,
  Space,
  Table,
  Tag,
  Typography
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

function estimateRefundBreakdown(ticket) {
  if (!ticket) return null;
  const giaVe = Number(ticket.gia_ve || 0);
  // Ước tính số giờ trước ngày khởi hành (SQL Server sẽ tính chính xác theo gio_di tại ga đi)
  let tyLePhi = 10;
  let ghiChuMoc = 'Trước giờ tàu chạy ≥ 24 giờ (mức phí 10%)';
  if (ticket.ngay_khoi_hanh) {
    const depMs = new Date(`${String(ticket.ngay_khoi_hanh).slice(0, 10)}T19:30:00+07:00`).getTime();
    const hoursLeft = (depMs - Date.now()) / 3600000;
    if (hoursLeft < 4) {
      tyLePhi = null;
      ghiChuMoc = 'Còn dưới 4 giờ hoặc đã qua giờ chạy (hệ thống sẽ từ chối hoàn vé – ERR_QUA_HAN_HOAN_4H)';
    } else if (hoursLeft < 24) {
      tyLePhi = 20;
      ghiChuMoc = 'Từ 4 giờ đến < 24 giờ trước giờ chạy (mức phí 20%)';
    }
  }
  const phiPhat = tyLePhi !== null ? Math.round((giaVe * tyLePhi) / 100 / 1000) * 1000 : 0;
  const tienHoan = tyLePhi !== null ? Math.max(0, giaVe - phiPhat) : 0;
  return { giaVe, tyLePhi, phiPhat, tienHoan, ghiChuMoc };
}

export default function MyTicketsPage({ currentUser }) {
  const { message } = App.useApp();
  const isStaff = currentUser?.vai_tro === 'A01' || currentUser?.vai_tro === 'A03';
  const [tickets, setTickets] = useState([]);
  const [loading, setLoading] = useState(false);
  const [refunding, setRefunding] = useState(false);
  const [keyword, setKeyword] = useState('');
  const [phoneKeyword, setPhoneKeyword] = useState('');
  const [refundReason, setRefundReason] = useState('Thay đổi kế hoạch cá nhân');
  const [refundModalTicket, setRefundModalTicket] = useState(null);
  const [activeShift, setActiveShift] = useState(null);

  useEffect(() => {
    if (currentUser?.vai_tro === 'A03') {
      apiService.getShifts({ trang_thai: 'DANG_MO' }).then((res) => {
        if (res.success && Array.isArray(res.data)) {
          setActiveShift(res.data[0] || null);
        }
      });
    } else {
      setActiveShift(null);
    }
  }, [currentUser?.id, currentUser?.vai_tro]);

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

  const refundEstimate = useMemo(() => estimateRefundBreakdown(refundModalTicket), [refundModalTicket]);

  const handleConfirmRefund = async () => {
    if (!refundModalTicket) return;
    setRefunding(true);
    try {
      const res = await apiService.refundTicket({
        ve_id: refundModalTicket.ve_id || refundModalTicket.id,
        ly_do: refundReason,
        ca_ban_ve_id: currentUser?.vai_tro === 'A03' ? (activeShift?.ca_ban_ve_id || null) : null,
        actor_id: currentUser?.id
      });
      if (!res.success) {
        message.error(`${res.code || res.error_code}: ${res.message}`);
        return;
      }
      message.success(
        `${res.message} — Phí phạt ${formatVnd(res.data.phi_phat)} · Hoàn trả ${formatVnd(res.data.tien_hoan_tra)}`
      );
      setRefundModalTicket(null);
      loadOrders(keyword, phoneKeyword);
    } finally {
      setRefunding(false);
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
    {
      title: 'Mác tàu',
      dataIndex: 'mac_tau',
      key: 'mac_tau',
      className: 'nowrap-cell',
      render: (v) => <Tag color="geekblue">{v}</Tag>
    },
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
      className: 'nowrap-cell',
      render: (v) => (
        <Text strong className="nowrap-cell">
          {formatVnd(v)}
        </Text>
      )
    },
    {
      title: 'Trạng thái',
      dataIndex: 'trang_thai',
      key: 'trang_thai',
      className: 'nowrap-cell',
      render: (st) => <Tag color={TICKET_STATUS_COLOR[st] || 'default'}>{st}</Tag>
    },
    {
      title: 'Thao tác',
      key: 'action',
      className: 'nowrap-cell',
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
        <Table
          rowKey={(r) => r.ve_id || r.id}
          loading={loading}
          dataSource={tickets}
          columns={columns}
          scroll={{ x: 960 }}
        />
      </Card>

      <Modal
        title={`Xác nhận hoàn vé ${refundModalTicket?.ma_ve || ''}`}
        open={Boolean(refundModalTicket)}
        onCancel={() => setRefundModalTicket(null)}
        okText="Xác nhận hoàn vé"
        cancelText="Hủy bỏ"
        okButtonProps={{ danger: true, loading: refunding }}
        onOk={handleConfirmRefund}
      >
        {refundEstimate && (
          <>
            <Descriptions size="small" bordered column={1} style={{ marginBottom: 12 }}>
              <Descriptions.Item label="Chặng đi → đến">
                <strong>
                  {refundModalTicket?.ten_ga_di} → {refundModalTicket?.ten_ga_den}
                </strong>
              </Descriptions.Item>
              <Descriptions.Item label="Giá vé gốc">
                <strong>{formatVnd(refundEstimate.giaVe)}</strong>
              </Descriptions.Item>
              <Descriptions.Item label="Tỷ lệ phí phạt dự kiến">
                {refundEstimate.tyLePhi !== null ? (
                  <Tag color={refundEstimate.tyLePhi === 10 ? 'blue' : 'orange'}>{refundEstimate.tyLePhi}%</Tag>
                ) : (
                  <Tag color="red">Không đủ điều kiện</Tag>
                )}
              </Descriptions.Item>
              <Descriptions.Item label="Số tiền phạt dự kiến">
                <Text type="danger" strong>
                  {formatVnd(refundEstimate.phiPhat)}
                </Text>
              </Descriptions.Item>
              <Descriptions.Item label="Số tiền hoàn lại dự kiến">
                <Text strong style={{ color: '#3f8600' }}>
                  {formatVnd(refundEstimate.tienHoan)}
                </Text>
              </Descriptions.Item>
            </Descriptions>

            <Alert
              type={refundEstimate.tyLePhi === null ? 'warning' : 'info'}
              showIcon
              style={{ marginBottom: 12 }}
              message={refundEstimate.ghiChuMoc}
              description="Hoàn vé sẽ giải phóng chỗ ngồi ngay lập tức. Số tiền hoàn cuối cùng do Stored Procedure sp_hoan_ve trên SQL Server tính chính xác theo giờ tàu chạy tại ga đi."
            />
          </>
        )}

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
