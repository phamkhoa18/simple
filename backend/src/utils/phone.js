/**
 * Chuẩn hóa số điện thoại theo E.164 (lưu dạng chỉ số, có mã quốc gia).
 * - Bỏ hết ký tự không phải số (space, +, -, dấu ngoặc...).
 * - Số VN bắt đầu bằng 0 → thay 0 bằng 84.
 * - Các nước khác: giữ nguyên chuỗi số (client gửi kèm mã vùng).
 * Trả về chuỗi chỉ chứa chữ số, dùng thống nhất cho lưu DB và tra cứu.
 */
function normalizePhone(phone) {
  if (phone == null || typeof phone !== 'string') return '';
  let digits = phone.replace(/\D/g, '');
  if (digits.length === 0) return '';
  // Việt Nam: 0xxxxxxxxx → 84xxxxxxxxx
  if (digits.startsWith('0') && digits.length >= 10) {
    digits = '84' + digits.slice(1);
  }
  return digits;
}

module.exports = { normalizePhone };
