export function formatVnd(amount) {
  if (amount === null || amount === undefined) return '0 đ';
  return `${Number(amount).toLocaleString('vi-VN')} đ`;
}

export function formatDateTime(iso) {
  if (!iso) return '—';
  const d = new Date(iso);
  return d.toLocaleString('vi-VN', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
  });
}
