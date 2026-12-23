import { useEffect, useState } from 'react';
import { App, Button, Card, Col, Progress, Result, Row, Select, Statistic, Table, Tag, Typography } from 'antd';
import { BarChartOutlined, DollarOutlined, RiseOutlined, TagOutlined } from '@ant-design/icons';
import { useNavigate } from 'react-router-dom';
import { apiService } from '../services/api';
import { formatVnd } from '../utils/format';

const { Title, Text } = Typography;

export default function DashboardPage({ currentUser }) {
  const { message } = App.useApp();
  const navigate = useNavigate();
  const hasAccess = currentUser?.vai_tro === 'A01' || currentUser?.vai_tro === 'A02';
  const [selectedTripId, setSelectedTripId] = useState(null);
  const [report, setReport] = useState(null);
  const [initialLoading, setInitialLoading] = useState(false);
  const [segmentLoading, setSegmentLoading] = useState(false);

  const loadReport = async (tripId, isFirstLoad = false) => {
    if (isFirstLoad) {
      setInitialLoading(true);
    } else {
      setSegmentLoading(true);
    }
    try {
      const res = await apiService.getReports(tripId, currentUser?.vai_tro);
      if (res.success) {
        setReport(res.data);
        if (!tripId && res.data?.segmentStats?.[0]?.chuyen_tau_id) {
          setSelectedTripId(Number(res.data.segmentStats[0].chuyen_tau_id));
        }
      } else {
        message.error(`${res.code || res.error_code}: ${res.message}`);
      }
    } finally {
      setInitialLoading(false);
      setSegmentLoading(false);
    }
  };

  useEffect(() => {
    if (hasAccess) {
      loadReport(null, true);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [hasAccess]);

  const handleTripChange = (tripId) => {
    setSelectedTripId(tripId);
    loadReport(tripId, false);
  };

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
          <Card loading={initialLoading}>
            <Statistic
              title="Doanh thu ròng (Thu - Hoàn)"
              value={summary.doanh_thu_rong || 0}
              formatter={(v) => formatVnd(v)}
              prefix={<DollarOutlined />}
              valueStyle={{ color: '#3f8600', fontSize: 22 }}
            />
            <Text type="secondary" style={{ fontSize: 12 }}>
              Đã gồm phí phạt hoàn giữ lại: {formatVnd(summary.tong_phi_phat || 0)}
            </Text>
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={initialLoading}>
            <Statistic
              title="Tổng thanh toán (THANH_CONG)"
              value={summary.tong_thanh_toan || 0}
              formatter={(v) => formatVnd(v)}
              prefix={<RiseOutlined />}
              valueStyle={{ fontSize: 22 }}
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={initialLoading}>
            <Statistic
              title="Tổng tiền hoàn trả vé"
              value={summary.tong_hoan_tra || 0}
              formatter={(v) => formatVnd(v)}
              valueStyle={{ color: '#cf1322', fontSize: 22 }}
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={initialLoading}>
            <Statistic
              title="Vé đang hiệu lực (DA_XUAT / DA_SOAT)"
              value={summary.tong_ve_hieu_luc || 0}
              formatter={(v) => Number(v).toLocaleString('vi-VN')}
              prefix={<TagOutlined />}
              valueStyle={{ fontSize: 22 }}
            />
          </Card>
        </Col>
      </Row>

      <Row gutter={[16, 16]}>
        <Col xs={24} lg={14}>
          <Card
            title={
              <span style={{ whiteSpace: 'normal' }}>
                <BarChartOutlined /> Tỷ lệ lấp đầy từng đoạn [Ga u → Ga u+1]
              </span>
            }
            extra={
              (report?.trips || []).length > 0 ? (
                <Select
                  style={{ width: 240, maxWidth: '100%' }}
                  value={selectedTripId}
                  onChange={handleTripChange}
                  showSearch
                  optionFilterProp="label"
                  options={(report?.trips || []).map((t) => ({
                    value: t.id,
                    label: `${t.mac_tau} – ${t.ten_tuyen}`
                  }))}
                />
              ) : null
            }
          >
            <Table
              rowKey={(r) => `${r.chuyen_tau_id}-${r.thu_tu_doan}`}
              loading={initialLoading || segmentLoading}
              size="small"
              pagination={false}
              dataSource={report?.segmentStats || []}
              columns={[
                { title: 'Đoạn #', dataIndex: 'thu_tu_doan', key: 'idx', width: 70, className: 'nowrap-cell' },
                { title: 'Chặng cơ bản', dataIndex: 'chang', key: 'chang', className: 'nowrap-cell' },
                {
                  title: 'Đã khóa / Tổng',
                  key: 'occ',
                  className: 'nowrap-cell',
                  render: (_, r) => `${r.so_cho_da_giu_ban} / ${r.tong_cho}`
                },
                {
                  title: 'Tỷ lệ lấp đầy',
                  dataIndex: 'ty_le_lap_day',
                  key: 'pct',
                  width: 200,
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
          <Card loading={initialLoading} title="Doanh thu theo mác tàu / tuyến">
            <Table
              rowKey="chuyen_tau_id"
              size="small"
              pagination={{ pageSize: 10 }}
              dataSource={report?.byTrain || []}
              columns={[
                {
                  title: 'Mác tàu / Tuyến',
                  key: 'mac_tau',
                  className: 'nowrap-cell',
                  render: (_, r) => (
                    <span>
                      <Tag color="blue">{r.mac_tau}</Tag>
                      <Text type="secondary" style={{ fontSize: 12 }}>
                        {r.ma_tuyen}
                      </Text>
                    </span>
                  )
                },
                {
                  title: 'Số vé',
                  key: 'cnt',
                  align: 'center',
                  className: 'nowrap-cell',
                  render: (_, r) => Number(r.so_ve_hieu_luc ?? 0).toLocaleString('vi-VN')
                },
                {
                  title: 'Doanh thu',
                  key: 'rev',
                  align: 'right',
                  className: 'nowrap-cell',
                  render: (_, r) => (
                    <Text strong className="nowrap-cell">
                      {formatVnd(r.doanh_thu ?? 0)}
                    </Text>
                  )
                }
              ]}
            />
          </Card>
        </Col>
      </Row>
    </div>
  );
}
