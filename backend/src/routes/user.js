const express = require('express');
const path = require('path');
const fs = require('fs');
const router = express.Router();
const mesibo = require('../services/mesibo');
const User = require('../models/User');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

const UPLOADS_DIR = path.join(__dirname, '../../uploads/avatars');
if (!fs.existsSync(UPLOADS_DIR)) {
  fs.mkdirSync(UPLOADS_DIR, { recursive: true });
}

const multer = require('multer');
const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, UPLOADS_DIR),
  filename: (req, file, cb) => {
    const ext = (file.mimetype === 'image/png') ? '.png' : '.jpg';
    cb(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${ext}`);
  },
});
const uploadMw = multer({
  storage,
  limits: { fileSize: 5 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const allowed = ['image/jpeg', 'image/png', 'image/webp'];
    if (allowed.includes(file.mimetype)) cb(null, true);
    else cb(new Error('Chỉ chấp nhận ảnh JPG, PNG, WebP'));
  },
});

function resolveUser(id) {
  if (id == null || id === '') return null;
  const uid = Number(id);
  if (!Number.isNaN(uid)) return User.findOne({ $or: [{ mesiboUid: uid }, { phone: String(id) }] });
  const normalized = normalizePhone(String(id).trim());
  return User.findOne({ phone: normalized || String(id).trim() });
}

/**
 * GET /api/user/profile?address=xxx hoặc ?uid=xxx
 * Trả về profile từ MongoDB: name, image (đường dẫn), phone.
 */
router.get('/profile', async (req, res) => {
  try {
    const { address, uid } = req.query || {};
    const id = (address || uid || '').toString().trim();
    if (!id) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_ID',
        message: 'Cần truyền address hoặc uid',
      });
    }
    const user = await resolveUser(id);
    if (!user) {
      return res.status(404).json({
        success: false,
        error: 'USER_NOT_FOUND',
        message: 'Không tìm thấy user',
      });
    }
    res.json({
      success: true,
      name: user.name || '',
      status: user.status || '',
      image: user.image || '',
      phone: user.phone || '',
    });
  } catch (e) {
    logger.errorRequest(req, 'User get profile', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.message,
    });
  }
});

/**
 * POST /api/user/profile
 * Body: { address hoặc uid, name?, image?, status? }
 * Cập nhật Mesibo + MongoDB. image chỉ lưu đường dẫn (URL/path).
 */
router.post('/profile', async (req, res) => {
  try {
    const { address, uid, name, image, status } = req.body || {};
    const id = uid != null ? Number(uid) : (address || '').toString().trim();
    if (!id && id !== 0) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_ID',
        message: 'Cần truyền address hoặc uid',
      });
    }

    const profile = {};
    if (name !== undefined) profile.name = name;
    if (image !== undefined) profile.image = image;
    if (status !== undefined) profile.status = status;
    if (Object.keys(profile).length === 0) {
      return res.status(400).json({
        success: false,
        error: 'EMPTY_PROFILE',
        message: 'Cần ít nhất một trường: name, image, status',
      });
    }

    await mesibo.updateUser(id, profile);

    const user = await resolveUser(id);
    if (user) {
      const update = {};
      if (name !== undefined) update.name = String(name).trim();
      if (status !== undefined) update.status = String(status).trim();
      if (image !== undefined) update.image = String(image).trim();
      if (Object.keys(update).length > 0) {
        await User.findByIdAndUpdate(user._id, { $set: update });
      }
    }

    res.json({ success: true, message: 'Đã cập nhật profile' });
  } catch (e) {
    logger.errorRequest(req, 'User profile', e);
    res.status(500).json({
      success: false,
      error: e.code || 'MESIBO_ERROR',
      message: e.cause || e.message,
    });
  }
});

/**
 * POST /api/user/upload-avatar
 * multipart: file (ảnh). Lưu file, trả về đường dẫn ảnh (URL) để client lưu vào profile.
 */
router.post('/upload-avatar', uploadMw.single('file'), (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_FILE',
        message: 'Cần gửi file ảnh (field: file)',
      });
    }
    const filename = req.file.filename;
    const imagePath = `/uploads/avatars/${filename}`;
    res.json({
      success: true,
      image: imagePath,
    });
  } catch (e) {
    logger.errorRequest(req, 'Upload avatar', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.message,
    });
  }
});

module.exports = router;
