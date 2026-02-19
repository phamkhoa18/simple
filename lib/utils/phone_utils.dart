/// Chuẩn hóa số điện thoại theo E.164 (chỉ số, có mã quốc gia).
/// Dùng thống nhất cho login, đăng ký, quên mật khẩu khi gửi lên API.
///
/// [countryDialCode]: mã vùng không có dấu + (ví dụ: "84").
/// [localNumber]: số nhập từ user (có thể có 0 đầu như 0901234567).
/// Trả về chuỗi chỉ chữ số, ví dụ: 84901234567.
String normalizePhoneForApi({
  required String countryDialCode,
  required String localNumber,
}) {
  final digits = localNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  final code = countryDialCode.replaceAll(RegExp(r'\D'), '');
  if (code.isEmpty) return digits;
  // Số VN: 0xxxxxxxxx → bỏ 0, thêm mã 84
  String numberPart = digits;
  if (digits.startsWith('0') && digits.length >= 10) {
    numberPart = digits.substring(1);
  }
  return code + numberPart;
}
