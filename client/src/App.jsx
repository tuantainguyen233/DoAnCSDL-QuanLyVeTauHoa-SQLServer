import { useState } from 'react';
import { Badge, ConfigProvider, Layout, Menu, Select, Space, Tag, Typography } from 'antd';
import {
  BarChartOutlined,
  CreditCardOutlined,
  SearchOutlined,
  ShopOutlined,
  SolutionOutlined
} from '@ant-design/icons';
import { BrowserRouter, Route, Routes, useLocation, useNavigate } from 'react-router-dom';
import { MOCK_USERS } from './data/mockData';
import { apiService } from './services/api';
import SearchAndSeatsPage from './pages/SearchAndSeatsPage';
import CheckoutPage from './pages/CheckoutPage';
import MyTicketsPage from './pages/MyTicketsPage';
import CounterShiftPage from './pages/CounterShiftPage';
import DashboardPage from './pages/DashboardPage';

const { Header, Content, Footer } = Layout;
const { Text } = Typography;

function AppShell() {
  const navigate = useNavigate();
  const location = useLocation();
  const [currentUser, setCurrentUser] = useState(MOCK_USERS[4]); // Mặc định khach_01 (A04 - Hành khách)
  const [activeHold, setActiveHold] = useState(null);

  const role = currentUser.vai_tro;
  const isStaff = role === 'A01' || role === 'A03';
  const menuItems = [
    { key: '/', icon: <SearchOutlined />, label: '1. Tìm chuyến & Ghế', roles: ['A01', 'A02', 'A03', 'A04'] },
    {
      key: '/checkout',
      icon: <CreditCardOutlined />,
      roles: ['A01', 'A03', 'A04'],
      label: (
        <Badge dot={Boolean(activeHold)}>
          <span style={{ color: '#fff' }}>2. Giỏ vé & Thanh toán</span>
        </Badge>
      )
    },
    {
      key: '/my-tickets',
      icon: <SolutionOutlined />,
      label: isStaff ? '3. Quản lý vé' : '3. Vé của tôi',
      roles: ['A01', 'A03', 'A04']
    },
    { key: '/counter', icon: <ShopOutlined />, label: '4. Quầy & Ca bán vé', roles: ['A01', 'A03'] },
    { key: '/dashboard', icon: <BarChartOutlined />, label: '5. Dashboard', roles: ['A01', 'A02'] }
  ].filter((item) => item.roles.includes(role));

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Header className="app-header">
        <div className="app-brand">
          <span>ĐSVN Demo – Nhóm 10 (75DCHT22)</span>
          <Tag color={apiService.isMockMode() ? 'orange' : 'green'}>
            {apiService.isMockMode() ? 'MOCK JSON' : 'API THẬT'}
          </Tag>
        </div>

        <Menu
          theme="dark"
          mode="horizontal"
          selectedKeys={[location.pathname]}
          items={menuItems}
          onClick={({ key }) => navigate(key)}
          style={{ flex: 1, minWidth: 0, marginLeft: 24, background: 'transparent' }}
        />

        <Space>
          <Text style={{ color: '#d9d9d9', fontSize: 12 }}>Vai trò test:</Text>
          <Select
            size="small"
            style={{ width: 220 }}
            value={currentUser.id}
            onChange={(id) => {
              const found = MOCK_USERS.find((u) => u.id === id);
              if (found) setCurrentUser(found);
            }}
            options={MOCK_USERS.map((u) => ({ value: u.id, label: u.ho_ten }))}
          />
        </Space>
      </Header>

      <Content style={{ padding: '20px 24px', maxWidth: 1360, width: '100%', margin: '0 auto' }}>
        <Routes>
          <Route
            path="/"
            element={<SearchAndSeatsPage currentUser={currentUser} onHoldCreated={setActiveHold} />}
          />
          <Route
            path="/checkout"
            element={
              <CheckoutPage
                activeHold={activeHold}
                currentUser={currentUser}
                onPaymentSuccess={() => setActiveHold(null)}
              />
            }
          />
          <Route path="/my-tickets" element={<MyTicketsPage currentUser={currentUser} />} />
          <Route path="/counter" element={<CounterShiftPage currentUser={currentUser} />} />
          <Route path="/dashboard" element={<DashboardPage currentUser={currentUser} />} />
        </Routes>
      </Content>

      <Footer style={{ textAlign: 'center', color: '#8c8c8c' }}>
        Đồ án Cơ sở dữ liệu (DC3HT53) – Hệ thống Quản lý Vé Tàu Hỏa Nhiều Chặng · Frontend ReactJS (Phần 6)
      </Footer>
    </Layout>
  );
}

export default function App() {
  return (
    <ConfigProvider theme={{ token: { colorPrimary: '#0050b3' } }}>
      <BrowserRouter>
        <AppShell />
      </BrowserRouter>
    </ConfigProvider>
  );
}
