import { useState } from 'react';
import { App as AntdApp, Badge, Button, ConfigProvider, Layout, Menu, Space, Tag, Typography } from 'antd';
import viVN from 'antd/locale/vi_VN';
import {
  BarChartOutlined,
  CreditCardOutlined,
  LoginOutlined,
  LogoutOutlined,
  SearchOutlined,
  ShopOutlined,
  SolutionOutlined
} from '@ant-design/icons';
import { BrowserRouter, Navigate, Route, Routes, useLocation, useNavigate } from 'react-router-dom';
import { apiService } from './services/api';
import LoginPage from './pages/LoginPage';
import SearchAndSeatsPage from './pages/SearchAndSeatsPage';
import CheckoutPage from './pages/CheckoutPage';
import MyTicketsPage from './pages/MyTicketsPage';
import CounterShiftPage from './pages/CounterShiftPage';
import DashboardPage from './pages/DashboardPage';

const { Header, Content, Footer } = Layout;
const { Text } = Typography;

const ROLE_COLOR = {
  A01: 'red',
  A02: 'purple',
  A03: 'blue',
  A04: 'green'
};

function readStoredUser() {
  try {
    const raw = localStorage.getItem('dsvn_user');
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

function AppShell() {
  const navigate = useNavigate();
  const location = useLocation();
  const [currentUser, setCurrentUser] = useState(readStoredUser);
  const [activeHold, setActiveHold] = useState(null);

  const handleAuthSuccess = ({ token, user }) => {
    localStorage.setItem('dsvn_token', token);
    localStorage.setItem('dsvn_user', JSON.stringify(user));
    setCurrentUser(user);
    if (user.vai_tro === 'A01' || user.vai_tro === 'A02') {
      navigate('/dashboard');
    } else if (user.vai_tro === 'A03') {
      navigate('/counter');
    } else {
      navigate('/');
    }
  };

  const handleLogout = () => {
    localStorage.removeItem('dsvn_token');
    localStorage.removeItem('dsvn_user');
    setCurrentUser(null);
    setActiveHold(null);
    navigate('/login');
  };

  const role = currentUser?.vai_tro;
  const isStaff = role === 'A01' || role === 'A03';

  const menuItems = currentUser
    ? [
        { key: '/', icon: <SearchOutlined />, label: '1. Tìm chuyến', roles: ['A01', 'A02', 'A03', 'A04'] },
        {
          key: '/checkout',
          icon: <CreditCardOutlined />,
          roles: ['A03', 'A04'],
          label: (
            <Badge dot={Boolean(activeHold)}>
              <span style={{ color: '#fff' }}>2. Thanh toán</span>
            </Badge>
          )
        },
        {
          key: '/my-tickets',
          icon: <SolutionOutlined />,
          label: isStaff ? '3. Quản lý vé' : '3. Vé của tôi',
          roles: ['A01', 'A03', 'A04']
        },
        { key: '/counter', icon: <ShopOutlined />, label: '4. Quầy & Ca', roles: ['A03'] },
        { key: '/dashboard', icon: <BarChartOutlined />, label: '5. Dashboard', roles: ['A01', 'A02'] }
      ].filter((item) => item.roles.includes(role))
    : [
        { key: '/login', icon: <LoginOutlined />, label: 'Đăng nhập / Đăng ký' },
        { key: '/search', icon: <SearchOutlined />, label: 'Tra cứu chuyến tàu' }
      ];

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Header className="app-header">
        <div className="app-brand">
          <span>ĐSVN – Nhóm 10</span>
          <Tag color={apiService.isMockMode() ? 'orange' : 'green'} style={{ marginInlineEnd: 0 }}>
            {apiService.isMockMode() ? 'MOCK JSON' : 'API THẬT'}
          </Tag>
        </div>

        <Menu
          theme="dark"
          mode="horizontal"
          disabledOverflow
          selectedKeys={[location.pathname]}
          items={menuItems}
          onClick={({ key }) => navigate(key)}
          className="app-nav-menu"
        />

        <Space size={8} className="app-user-bar">
          {currentUser ? (
            <>
              <Tag color={ROLE_COLOR[currentUser.vai_tro] || 'default'} style={{ marginInlineEnd: 0 }}>
                {currentUser.vai_tro}
              </Tag>
              <Text style={{ color: '#fff', whiteSpace: 'nowrap' }}>
                {currentUser.ho_ten}
                {currentUser.ga_cong_tac_id === 1 ? ' (Ga HN)' : currentUser.ga_cong_tac_id === 10 ? ' (Ga SG)' : ''}
              </Text>
              <Button size="small" icon={<LogoutOutlined />} onClick={handleLogout}>
                Đăng xuất
              </Button>
            </>
          ) : (
            <Button type="primary" size="small" icon={<LoginOutlined />} onClick={() => navigate('/login')}>
              Đăng nhập
            </Button>
          )}
        </Space>
      </Header>

      <Content style={{ padding: '20px 24px', maxWidth: 1360, width: '100%', margin: '0 auto' }}>
        <Routes>
          <Route path="/login" element={<LoginPage onAuthSuccess={handleAuthSuccess} />} />
          <Route
            path="/search"
            element={<SearchAndSeatsPage currentUser={currentUser} onHoldCreated={setActiveHold} />}
          />
          <Route
            path="/"
            element={
              currentUser ? (
                <SearchAndSeatsPage currentUser={currentUser} onHoldCreated={setActiveHold} />
              ) : (
                <Navigate to="/login" replace />
              )
            }
          />
          <Route
            path="/checkout"
            element={
              currentUser ? (
                <CheckoutPage
                  activeHold={activeHold}
                  currentUser={currentUser}
                  onPaymentSuccess={() => setActiveHold(null)}
                />
              ) : (
                <Navigate to="/login" replace />
              )
            }
          />
          <Route
            path="/my-tickets"
            element={currentUser ? <MyTicketsPage currentUser={currentUser} /> : <Navigate to="/login" replace />}
          />
          <Route
            path="/counter"
            element={currentUser ? <CounterShiftPage currentUser={currentUser} /> : <Navigate to="/login" replace />}
          />
          <Route
            path="/dashboard"
            element={currentUser ? <DashboardPage currentUser={currentUser} /> : <Navigate to="/login" replace />}
          />
          <Route path="*" element={<Navigate to={currentUser ? '/' : '/login'} replace />} />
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
    <ConfigProvider locale={viVN} theme={{ token: { colorPrimary: '#0050b3' } }}>
      <AntdApp>
        <BrowserRouter>
          <AppShell />
        </BrowserRouter>
      </AntdApp>
    </ConfigProvider>
  );
}
