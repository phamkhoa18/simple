const path = require('path');
const express = require('express');
const cors = require('cors');
const morgan = require('morgan');
const config = require('./config');
const db = require('./db');
const logger = require('./logger');
const authRoutes = require('./routes/auth');
const userRoutes = require('./routes/user');
const friendRoutes = require('./routes/friends');
const groupRoutes = require('./routes/groups');
const mediaRoutes = require('./routes/media');
const callRoutes = require('./routes/calls');
const chatRoutes = require('./routes/chat');

const app = express();

app.use(cors());
app.use(morgan('dev'));
app.use(express.json());
app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

// Health check
app.get('/health', (req, res) => {
  res.json({ ok: true, service: 'simple-backend', mesibo: !!config.mesibo.appToken });
});

// API
app.use('/api/auth', authRoutes);
app.use('/api/user', userRoutes);
app.use('/api/friends', friendRoutes);
app.use('/api/groups', groupRoutes);
app.use('/api/media', mediaRoutes);
app.use('/api/calls', callRoutes);
app.use('/api/chat', chatRoutes);

// 404
app.use((req, res) => {
  logger.log('WARN', req.method, req.originalUrl, '→ 404 NOT_FOUND');
  res.status(404).json({ success: false, error: 'NOT_FOUND' });
});

// Error handler – mọi lỗi đều log ra (method, path, message, stack)
app.use((err, req, res, next) => {
  logger.errorRequest(req, err.message || 'SERVER_ERROR', err);
  res.status(500).json({ success: false, error: 'SERVER_ERROR', message: err.message });
});

const PORT = config.port;
if (!config.mesibo.appToken) {
  console.warn('Cảnh báo: MESIBO_APP_TOKEN chưa cấu hình. Tạo file .env từ .env.example và thêm token từ https://console.mesibo.com');
}

db.connect()
  .then(() => {
    const HOST = '0.0.0.0';
    app.listen(PORT, HOST, () => {
      console.log(`Simple Backend đang chạy: http://localhost:${PORT} (listen ${HOST}:${PORT})`);
      console.log('  - POST /api/auth/verify-otp (phone, otp) -> OTP mặc định 111111');
      console.log('  - POST /api/auth/register  (phone, otp, password, name?) -> đăng ký + token');
      console.log('  - POST /api/auth/login     (phone, password) -> đăng nhập + token');
      console.log('  - POST /api/auth/reset-password (phone, otp, newPassword) -> quên mật khẩu');
      console.log('  - POST /api/auth/mesibo-token (address|phone) -> token');
      console.log('  - GET  /api/user/profile   (address|uid)');
      console.log('  - POST /api/user/profile   (address|uid, name?, image?, status?)');
      console.log('  - POST /api/user/upload-avatar (multipart: file)');
      console.log('  - POST /api/friends/request   | /accept | /reject | GET /api/friends | /requests/received | /requests/sent');
      console.log('  - POST /api/groups           | GET /api/groups | GET /api/groups/:id | POST/DELETE /api/groups/:id/members');
      console.log('  - POST /api/media/upload      | /api/media/upload-multiple | GET /api/media/list');
      console.log('  - POST /api/calls/start      | POST /api/calls/end | GET /api/calls/history');
      console.log('  - POST /api/chat/send (fromPhone, toPhone, text) | GET /api/chat/messages?phone=&peer=&limit=50');
    });
  })
  .catch((err) => {
    logger.error('Không thể kết nối MongoDB', err);
    process.exit(1);
  });
