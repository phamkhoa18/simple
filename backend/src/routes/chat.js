const express = require('express');
const router = express.Router();
const Message = require('../models/Message');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

/**
 * POST /api/chat/send
 * Body: { fromPhone, toPhone, text }
 * Lưu tin nhắn vào MongoDB. Dùng cho web (và device dual-write để web thấy tin từ device).
 */
router.post('/send', async (req, res) => {
  try {
    const { fromPhone, toPhone, text } = req.body || {};
    const from = normalizePhone((fromPhone || '').toString().trim());
    const to = normalizePhone((toPhone || '').toString().trim());
    const content = (text || '').toString().trim();
    if (!from || !to) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PHONE',
        message: 'Cần fromPhone và toPhone',
      });
    }
    if (!content) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_TEXT',
        message: 'Nội dung tin nhắn không được trống',
      });
    }
    const doc = await Message.create({ fromPhone: from, toPhone: to, text: content });
    res.status(201).json({
      success: true,
      id: doc._id.toString(),
      createdAt: doc.createdAt,
    });
  } catch (e) {
    logger.errorRequest(req, 'Chat send', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.message,
    });
  }
});

/**
 * GET /api/chat/messages?phone=xxx&peer=xxx&limit=50
 * Lấy tin nhắn giữa phone và peer (theo thời gian mới nhất, limit mặc định 50).
 */
router.get('/messages', async (req, res) => {
  try {
    const phone = normalizePhone((req.query.phone || '').toString().trim());
    const peer = normalizePhone((req.query.peer || '').toString().trim());
    const limit = Math.min(parseInt(req.query.limit, 10) || 50, 100);
    if (!phone || !peer) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PARAMS',
        message: 'Cần phone và peer',
      });
    }
    const list = await Message.find({
      $or: [
        { fromPhone: phone, toPhone: peer },
        { fromPhone: peer, toPhone: phone },
      ],
    })
      .sort({ createdAt: 1 })
      .limit(limit)
      .lean();
    res.json({
      success: true,
      messages: list.map((m) => ({
        id: m._id.toString(),
        fromPhone: m.fromPhone,
        toPhone: m.toPhone,
        text: m.text,
        createdAt: m.createdAt,
      })),
    });
  } catch (e) {
    logger.errorRequest(req, 'Chat messages', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.message,
    });
  }
});

module.exports = router;
