require('dotenv').config();

// Mesibo yêu cầu appid dạng chấm (com.xxx.xxx), không được là số (ví dụ 566830)
function getMesiboAppId() {
  const raw = process.env.MESIBO_APP_ID || '';
  const s = String(raw).trim();
  if (!s || /^\d+$/.test(s)) return 'com.example.simple_vincode_flutter';
  return s;
}

module.exports = {
  port: process.env.PORT || 3000,
  mongodbUri: process.env.MONGODB_URI || 'mongodb://localhost:27017/simple_backend',
  mesibo: {
    apiUrl: 'https://api.mesibo.com/backend/',
    appToken: process.env.MESIBO_APP_TOKEN,
    appId: getMesiboAppId(),
    // token expiry (phút). Tài liệu: 525600 = 1 năm (mặc định). Dùng 525600 trở lên, tránh regenerate quá nhiều.
    tokenExpiry: Number(process.env.MESIBO_TOKEN_EXPIRY) || 525600,
  },
};
