const express = require('express');
const path = require('path');
const fs = require('fs');
const mongoose = require('mongoose');
const router = express.Router();
const multer = require('multer');
const User = require('../models/User');
const Media = require('../models/Media');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

const UPLOAD_BASE = path.join(__dirname, '../../uploads');
const MEDIA_DIRS = {
  chat: path.join(UPLOAD_BASE, 'chat'),
  group: path.join(UPLOAD_BASE, 'group'),
  profile: path.join(UPLOAD_BASE, 'profile'),
  avatar: path.join(UPLOAD_BASE, 'avatars'),
};
Object.values(MEDIA_DIRS).forEach((dir) => {
  if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
});

function getMediaType(mimetype) {
  if (!mimetype) return 'file';
  const m = mimetype.toLowerCase();
  if (m.startsWith('image/')) return 'image';
  if (m.startsWith('video/')) return 'video';
  return 'file';
}

function getSubPath(scope) {
  const d = MEDIA_DIRS[scope] || MEDIA_DIRS.chat;
  return path.relative(UPLOAD_BASE, d);
}

const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    const scope = (req.body && req.body.scope) || 'chat';
    const dir = MEDIA_DIRS[scope] || MEDIA_DIRS.chat;
    cb(null, dir);
  },
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname) || (file.mimetype === 'image/png' ? '.png' : '.jpg');
    cb(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${ext}`);
  },
});

const imageVideoFilter = (req, file, cb) => {
  const allowed = [
    'image/jpeg', 'image/png', 'image/webp', 'image/gif',
    'video/mp4', 'video/quicktime', 'video/webm', 'video/x-msvideo',
  ];
  if (allowed.includes(file.mimetype)) cb(null, true);
  else cb(new Error('Chỉ chấp nhận ảnh (JPEG, PNG, WebP, GIF) hoặc video (MP4, MOV, WebM, AVI)'));
};

const anyFileFilter = (req, file, cb) => {
  const allowed = [
    'image/jpeg', 'image/png', 'image/webp', 'image/gif',
    'video/mp4', 'video/quicktime', 'video/webm', 'video/x-msvideo',
    'application/pdf', 'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/plain', 'application/zip', 'application/x-rar-compressed',
  ];
  if (allowed.includes(file.mimetype) || file.mimetype.startsWith('image/') || file.mimetype.startsWith('video/')) {
    cb(null, true);
  } else {
    cb(new Error('Loại file không được hỗ trợ'));
  }
};

const uploadSingle = multer({
  storage,
  limits: { fileSize: 50 * 1024 * 1024 },
  fileFilter: anyFileFilter,
});

const uploadMultiple = multer({
  storage,
  limits: { fileSize: 50 * 1024 * 1024 },
  fileFilter: imageVideoFilter,
}).array('files', 20);

async function resolveUploader(phone) {
  if (!phone || !String(phone).trim()) return null;
  const normalized = normalizePhone(String(phone).trim());
  return User.findOne({ phone: normalized || String(phone).trim() });
}

/**
 * POST /api/media/upload
 * Multipart: file (1 file), body: phone, scope (chat|group|profile|avatar), peerId?, groupId?, mesiboMessageId?
 * Trả về 1 media (url, path, type, id).
 */
router.post('/upload', uploadSingle.single('file'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: 'MISSING_FILE', message: 'Cần gửi file (field: file)' });
    }
    const phone = (req.body.phone || req.body.address || '').toString().trim();
    const uploader = await resolveUploader(phone);
    if (!uploader) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const scope = (req.body.scope || 'chat').toString().trim() || 'chat';
    const peerId = (req.body.peerId || '').toString().trim();
    const groupId = (req.body.groupId || '').toString().trim();
    const mesiboMessageId = req.body.mesiboMessageId != null ? Number(req.body.mesiboMessageId) : null;

    const subPath = getSubPath(scope);
    const relativePath = `${subPath}/${req.file.filename}`;
    const url = `/uploads/${relativePath.replace(/\\/g, '/')}`;
    const type = getMediaType(req.file.mimetype);

    const doc = await Media.create({
      uploadedBy: uploader._id,
      type,
      scope,
      path: relativePath,
      url,
      filename: req.file.filename,
      originalName: req.file.originalname || '',
      size: req.file.size || 0,
      mimeType: req.file.mimetype || '',
      peerId: peerId || undefined,
      groupId: groupId && mongoose.Types.ObjectId.isValid(groupId) ? groupId : undefined,
      mesiboMessageId,
    });

    res.status(201).json({
      success: true,
      media: {
        id: doc._id.toString(),
        type: doc.type,
        scope: doc.scope,
        path: doc.path,
        url: doc.url,
        filename: doc.filename,
        originalName: doc.originalName,
        size: doc.size,
        mimeType: doc.mimeType,
        peerId: doc.peerId || '',
        groupId: doc.groupId ? doc.groupId.toString() : '',
        mesiboMessageId: doc.mesiboMessageId,
        createdAt: doc.createdAt,
      },
    });
  } catch (e) {
    logger.errorRequest(req, 'Media upload', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * POST /api/media/upload-multiple
 * Multipart: files[] (nhiều ảnh/video), body: phone, scope, peerId?, groupId?, mesiboMessageId?
 * Trả về danh sách media.
 */
router.post('/upload-multiple', (req, res) => {
  uploadMultiple(req, res, async (err) => {
    if (err) {
      return res.status(400).json({ success: false, error: 'UPLOAD_ERROR', message: err.message });
    }
    try {
      const files = req.files || [];
      if (files.length === 0) {
        return res.status(400).json({ success: false, error: 'MISSING_FILES', message: 'Cần gửi ít nhất 1 file (field: files)' });
      }
      const phone = (req.body.phone || req.body.address || '').toString().trim();
      const uploader = await resolveUploader(phone);
      if (!uploader) {
        return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
      }
      const scope = (req.body.scope || 'chat').toString().trim() || 'chat';
      const peerId = (req.body.peerId || '').toString().trim();
      const groupId = (req.body.groupId || '').toString().trim();
      const mesiboMessageId = req.body.mesiboMessageId != null ? Number(req.body.mesiboMessageId) : null;
      const validGroupId = groupId && mongoose.Types.ObjectId.isValid(groupId) ? groupId : undefined;

      const subPath = getSubPath(scope);
      const results = [];
      for (const file of files) {
        const relativePath = `${subPath}/${file.filename}`;
        const url = `/uploads/${relativePath.replace(/\\/g, '/')}`;
        const type = getMediaType(file.mimetype);
        const doc = await Media.create({
          uploadedBy: uploader._id,
          type,
          scope,
          path: relativePath,
          url,
          filename: file.filename,
          originalName: file.originalname || '',
          size: file.size || 0,
          mimeType: file.mimetype || '',
          peerId: peerId || undefined,
          groupId: validGroupId,
          mesiboMessageId,
        });
        results.push({
          id: doc._id.toString(),
          type: doc.type,
          scope: doc.scope,
          path: doc.path,
          url: doc.url,
          filename: doc.filename,
          originalName: doc.originalName,
          size: doc.size,
          mimeType: doc.mimeType,
          peerId: doc.peerId || '',
          groupId: doc.groupId ? doc.groupId.toString() : '',
          mesiboMessageId: doc.mesiboMessageId,
          createdAt: doc.createdAt,
        });
      }
      res.status(201).json({ success: true, media: results });
    } catch (e) {
      logger.errorRequest(req, 'Media upload-multiple', e);
      res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
    }
  });
});

/**
 * GET /api/media/list
 * Query: phone, scope?, type?, peerId?, groupId?, limit?, skip?
 */
router.get('/list', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const uploader = await resolveUploader(phone);
    if (!uploader) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const filter = { uploadedBy: uploader._id };
    if (req.query.scope) filter.scope = req.query.scope;
    if (req.query.type) filter.type = req.query.type;
    if (req.query.peerId) filter.peerId = req.query.peerId;
    if (req.query.groupId) filter.groupId = req.query.groupId;

    const limit = Math.min(parseInt(req.query.limit, 10) || 50, 100);
    const skip = parseInt(req.query.skip, 10) || 0;
    const list = await Media.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).lean();
    res.json({
      success: true,
      media: list.map((m) => ({
        id: m._id.toString(),
        type: m.type,
        scope: m.scope,
        path: m.path,
        url: m.url,
        thumbnailPath: m.thumbnailPath,
        thumbnailUrl: m.thumbnailUrl,
        filename: m.filename,
        originalName: m.originalName,
        size: m.size,
        mimeType: m.mimeType,
        duration: m.duration,
        width: m.width,
        height: m.height,
        peerId: m.peerId || '',
        groupId: m.groupId ? m.groupId.toString() : '',
        mesiboMessageId: m.mesiboMessageId,
        createdAt: m.createdAt,
      })),
    });
  } catch (e) {
    logger.errorRequest(req, 'Media list', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

module.exports = router;
