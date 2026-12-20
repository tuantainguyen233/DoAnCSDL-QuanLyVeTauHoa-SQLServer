import { useEffect, useState } from 'react';
import { Button, Card, Col, Progress, Result, Row, Select, Statistic, Table, Tag, Typography, message } from 'antd';
import { BarChartOutlined, DollarOutlined, RiseOutlined, TagOutlined } from '@ant-design/icons';
import { useNavigate } from 'react-router-dom';
import { apiService } from '../services/api';
import { formatVnd } from '../utils/format';

const { Title, Text } = Typography;

export default function DashboardPage({ currentUser }) {
  const navigate = useNavigate();
  const hasAccess = currentUser?.vai_tro === 'A01' || currentUser?.vai_tro === 'A02';
  const [selectedTripId, setSelectedTripId] = useState(1);
  const [report, setReport] = useState(null);
  const [loading, setLoading] = useState(false);

  const loadReport = async (tripId) => {
    setLoading(true);
    try {
      const res = await apiService.getReports(tripId, currentUser?.vai_tro);
      if (res.success) {
        setReport(res.data);
      } else {
        message.error(`${res.error_code}: ${res.message}`);
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (hasAccess) {
      loadReport(selectedTripId);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedTripId, hasAccess]);

  if (!hasAccess) {
    return (
      <Card>
        <Result
          status="403"
          title="403 – Không có quyền xem Dashboard Báo cáo"
          subTitle={`Tài khoản hiện tại (${currentUser?.ho_ten}) không có quyền xem thống kê doanh thu & tỷ lệ lấp đầy toàn mạng lưới (chỉ dành cho A01 và A02).`}
          extra={
            <Button type="primary" onClick={() => navigate('/')}>
              Quay lại Tìm chuyến &amp; Đặt vé
            </Button>
          }
        />
      </Card>
    );
  }

  const summary = report?.summary || {};

  return (
    <div>
      <Title level={4} style={{ marginTop: 0 }}>
        5. Dashboard Doanh thu ròng &amp; Tỷ lệ lấp đầy từng đoạn (UC17 / BR13)
      </Title>

      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title="Doanh thu ròng (BR13)"
              value={summary.doanh_thu_rong || 0}
              suffix="đ"
              prefix={<DollarOutlined />}
              valueStyle={{ color: '#3f8600' }}
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title="Tổng thanh toán"
              value={summary.tong_thanh_toan || 0}
              suffix="đ"
              prefix={<RiseOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title="Tổng hoàn trả vé"
              value={summary.tong_hoan_tra || 0}
              suffix="đ"
              valueStyle={{ color: '#cf1322' }}
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title="Vé đang hiệu lực"
              value={summary.tong_ve_hieu_luc || 0}
              prefix={<TagOutlined />}
            />
          </Card>
        </Col>
      </Row>

      <Row gutter={[16, 16]}>
        <Col xs={24} lg={14}>
          <Card
            loading={loading}
            title={
              <span>
                <BarChartOutlined /> Tỷ lệ lấp đầy từng đoạn cơ bản [Ga u → Ga u+1]
              </span>
            }
            extra={
              (report?.trips || []).length > 0 ? (
                <Select
                  style={{ width: 250 }}
                  value={selectedTripId}
                  onChange={setSelectedTripId}
                  options={(report?.trips || []).map((t) => ({
                    value: t.id,
                    label: `${t.mac_tau} – ${t.ten_tuyen}`
                  }))}
                />
              ) : null
            }
          >
            <Table
              rowKey={(r, idx) => `${r.chuyen_tau_id || ''}-${r.thu_tu_doan || idx}`}
              size="small"
              pagination={false}
              dataSource={report?.segmentStats || []}
              columns={[
                { title: 'Đoạn #', dataIndex: 'thu_tu_doan', key: 'idx', width: 70 },
                { title: 'Chặng cơ bản', dataIndex: 'chang', key: 'chang' },
                {
                  title: 'Đã giữ / bán',
                  key: 'occ',
                  render: (_, r) => `${r.so_cho_da_giu_ban} / ${r.tong_cho}`
                },
                {
                  title: 'Tỷ lệ lấp đầy',
                  dataIndex: 'ty_le_lap_day',
                  key: 'pct',
                  width: 220,
                  render: (pct) => (
                    <Progress
                      percent={pct}
                      size="small"
                      status={pct >= 80 ? 'exception' : 'active'}
                    />
                  )
                }
              ]}
            />
          </Card>
        </Col>

        <Col xs={24} lg={10}>
          <Card loading={loading} title="Doanh thu theo mác tàu / tuyến">
            <Table
              rowKey={(r, idx) => r.trip_id || `${r.mac_tau || r.ten_tuyen || 'row'}-${idx}`}
              size="small"
              pagination={false}
              dataSource={report?.byTrain || []}
              columns={[
                {
                  title: 'Mác tàu / Tuyến',
                  key: 'mac_tau',
                  render: (_, r) => <Tag color="blue">{r.mac_tau || r.ten_tuyen || r.ngay || '—'}</Tag>
                },
                {
                  title: 'Số vé',
                  key: 'cnt',
                  align: 'center',
                  render: (_, r) => r.so_ve_hieu_luc ?? r.so_ve ?? 0
                },
                {
                  title: 'Doanh thu',
                  key: 'rev',
                  align: 'right',
                  render: (_, r) => <Text strong>{formatVnd(r.doanh_thu ?? r.doanh_thu_rong ?? 0)}</Text>
                }
              ]}
            />
          </Card>
        </Col>
      </Row>
    </div>
  );
}
