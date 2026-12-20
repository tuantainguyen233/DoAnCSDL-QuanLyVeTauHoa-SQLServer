import { useEffect, useState } from 'react';
import { Tag } from 'antd';
import { ClockCircleOutlined } from '@ant-design/icons';

export default function CountdownTimer({ expiresAt, onExpire }) {
  const [remainingSec, setRemainingSec] = useState(() => {
    if (!expiresAt) return 0;
    return Math.max(0, Math.floor((new Date(expiresAt).getTime() - Date.now()) / 1000));
  });

  useEffect(() => {
    if (!expiresAt) {
      setRemainingSec(0);
      return undefined;
    }

    const update = () => {
      const diff = Math.max(0, Math.floor((new Date(expiresAt).getTime() - Date.now()) / 1000));
      setRemainingSec(diff);
      if (diff <= 0 && onExpire) {
        onExpire();
      }
    };

    update();
    const timer = setInterval(update, 1000);
    return () => clearInterval(timer);
  }, [expiresAt, onExpire]);

  const mins = String(Math.floor(remainingSec / 60)).padStart(2, '0');
  const secs = String(remainingSec % 60).padStart(2, '0');
  const isExpired = remainingSec <= 0;

  return (
    <Tag
      icon={<ClockCircleOutlined />}
      color={isExpired ? 'error' : remainingSec <= 120 ? 'warning' : 'processing'}
      style={{ fontSize: 15, padding: '4px 12px', fontWeight: 600 }}
    >
      {isExpired ? 'Hết hạn giữ chỗ (00:00)' : `Còn lại: ${mins}:${secs}`}
    </Tag>
  );
}
