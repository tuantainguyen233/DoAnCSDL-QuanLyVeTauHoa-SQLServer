import { useState } from 'react';
import {
  Alert,
  Button,
  Card,
  Col,
  Form,
  Input,
  Row,
  Space,
  Table,
  Tabs,
  Tag,
  Typography,
  message
} from 'antd';
import { LockOutlined, LoginOutlined, MailOutlined, PhoneOutlined, UserAddOutlined, UserOutlined } from '@ant-design/icons';
import { MOCK_USERS } from '../data/mockData';
import { apiService } from '../services/api';

const { Title, Text } = Typography;

const ROLE_COLOR = {
  A01: 'red',
  A02: 'purple',
  A03: 'blue',
  A04: 'green'
};

export default function LoginPage({ onAuthSuccess }) {
  const [loginForm] = Form.useForm();
  const [registerForm] = Form.useForm();
  const [loading, setLoading] = useState(false);

  const handleLogin = async (values) => {
    setLoading(true);
    try {
      const res = await apiService.login(values);
      if (!res.success) {
        message.error(`${res.error_code}: ${res.message}`);
        return;
      }
      message.success(`${res.message} (${res.data.user.ho_ten} – ${res.data.user.vai_tro})`);
      onAuthSuccess(res.data);
    } finally {
      setLoading(false);
    }
  };

  const handleRegister = async (values) => {
    setLoading(true);
    try {
      const res = await apiService.register(values);
      if (!res.success) {
        message.error(`${res.error_code}: ${res.message}`);
        return;
      }
      message.success(res.message);
      onAuthSuccess(res.data);
    } finally {
      setLoading(false);
    }
  };

  const handleQuickLogin = (user) => {
    loginForm.setFieldsValue({
      ten_dang_nhap: user.ten_dang_nhap,
      mat_khau: user.mat_khau_demo
    });
    handleLogin({
      ten_dang_nhap: user.ten_dang_nhap,
      mat_khau: user.mat_khau_demo
    });
  };

  return (
    <Row gutter={[24, 24]} justify="center" style={{ marginTop: 12 }}>
      <Col xs={24} md={10} lg={9}>
        <Card>
          <div style={{ textAlign: 'center', marginBottom: 16 }}>
            <Title level={3} style={{ marginBottom: 4, color: '#003a70' }}>
              Hệ thống Vé Tàu Hỏa Đường Dài
            </Title>
            <Text type="secondary">Đăng nhập theo tài khoản &amp; phân quyền A01–A04 (dbo.nguoi_dung)</Text>
          </div>

          <Tabs
            centered
            items={[
              {
                key: 'login',
                label: (
                  <span>
                    <LoginOutlined /> Đăng nhập
                  </span>
                ),
                children: (
                  <Form form={loginForm} layout="vertical" onFinish={handleLogin} initialValues={{ ten_dang_nhap: 'khach_01', mat_khau: '123456' }}>
                    <Form.Item
                      label="Tên đăng nhập"
                      name="ten_dang_nhap"
                      rules={[{ required: true, message: 'Vui lòng nhập tên đăng nhập' }]}
                    >
                      <Input prefix={<UserOutlined />} placeholder="VD: khach_01, nv_banve_hn, admin_01" />
                    </Form.Item>

                    <Form.Item
                      label="Mật khẩu"
                      name="mat_khau"
                      rules={[{ required: true, message: 'Vui lòng nhập mật khẩu' }]}
                    >
                      <Input.Password prefix={<LockOutlined />} placeholder="Mật khẩu demo: 123456" />
                    </Form.Item>

                    <Button type="primary" htmlType="submit" block size="large" loading={loading}>
                      Đăng nhập hệ thống
                    </Button>
                  </Form>
                )
              },
              {
                key: 'register',
                label: (
                  <span>
                    <UserAddOutlined /> Đăng ký (A04)
                  </span>
                ),
                children: (
                  <Form form={registerForm} layout="vertical" onFinish={handleRegister}>
                    <Form.Item
                      label="Tên đăng nhập"
                      name="ten_dang_nhap"
                      rules={[{ required: true, min: 3, message: 'Tối thiểu 3 ký tự' }]}
                    >
                      <Input prefix={<UserOutlined />} placeholder="khach_03" />
                    </Form.Item>
                    <Form.Item
                      label="Mật khẩu"
                      name="mat_khau"
                      rules={[{ required: true, min: 6, message: 'Mật khẩu tối thiểu 6 ký tự' }]}
                    >
                      <Input.Password prefix={<LockOutlined />} placeholder="Tối thiểu 6 ký tự" />
                    </Form.Item>
                    <Form.Item
                      label="Họ và tên"
                      name="ho_ten"
                      rules={[{ required: true, message: 'Nhập họ và tên' }]}
                    >
                      <Input placeholder="Phạm Quang Tùng" />
                    </Form.Item>
                    <Form.Item
                      label="Số điện thoại"
                      name="sdt"
                      rules={[{ pattern: /^0\d{9}$/, message: 'SĐT phải gồm 10 chữ số bắt đầu bằng 0' }]}
                    >
                      <Input prefix={<PhoneOutlined />} placeholder="09xxxxxxxx" />
                    </Form.Item>
                    <Form.Item label="Email (có thể bỏ trống)" name="email" rules={[{ type: 'email', message: 'Email không hợp lệ' }]}>
                      <Input prefix={<MailOutlined />} placeholder="email@example.com" />
                    </Form.Item>
                    <Button type="primary" htmlType="submit" block size="large" loading={loading}>
                      Đăng ký tài khoản Hành khách
                    </Button>
                  </Form>
                )
              }
            ]}
          />
        </Card>
      </Col>

      <Col xs={24} md={14} lg={13}>
        <Card title="Tài khoản mẫu trong SQL Server (dbo.nguoi_dung)">
          <Alert
            type="info"
            showIcon
            style={{ marginBottom: 12 }}
            message={
              apiService.isMockMode()
                ? "Đang ở chế độ MOCK JSON: bấm 'Đăng nhập nhanh' ở từng dòng (mật khẩu: 123456)"
                : 'Đang kết nối Backend thật: dùng tài khoản đã hash bcrypt trong SQL hoặc tự tạo ở tab Đăng ký (A04)'
            }
          />
          <Table
            rowKey="id"
            size="small"
            pagination={false}
            dataSource={MOCK_USERS}
            columns={[
              {
                title: 'Vai trò',
                dataIndex: 'vai_tro',
                width: 80,
                render: (vt) => <Tag color={ROLE_COLOR[vt]}>{vt}</Tag>
              },
              {
                title: 'Tên đăng nhập',
                dataIndex: 'ten_dang_nhap',
                render: (v) => <Text code>{v}</Text>
              },
              { title: 'Họ và tên', dataIndex: 'ho_ten' },
              {
                title: 'Phạm vi / Ga công tác',
                dataIndex: 'vai_tro_ten'
              },
              {
                title: 'Thao tác',
                width: 130,
                render: (_, user) => (
                  <Space>
                    <Button size="small" type="primary" ghost onClick={() => handleQuickLogin(user)}>
                      Đăng nhập nhanh
                    </Button>
                  </Space>
                )
              }
            ]}
          />
        </Card>
      </Col>
    </Row>
  );
}
