const express = require('express');
const router = express.Router();
const User = require('../models/User');
const CallLog = require('../models/CallLog');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

async function userByPhone(phone) {
  if (!phone || !String(phone).trim()) return null;
  const normalized = normalizePhone(String(phone).trim());
  return User.findOne({ phone: normalized || String(phone).trim() });
}

/**
 * Bắt đầu cuộc gọi (ghi log).
 * Body: { callerPhone, calleePhone?, groupId?, type: 'voice'|'video', mesiboCallId? }
 */
router.post('/start', async (req, res) => {
  try {
    const { callerPhone, calleePhone, groupId, type, mesiboCallId } = req.body || {};
    const caller = await userByPhone(callerPhone);
    if (!caller) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Người gọi không tồn tại' });
    }
    if (!type || !['voice', 'video'].includes(type)) {
      return res.status(400).json({ success: false, error: 'INVALID_TYPE', message: 'type phải là voice hoặc video' });
    }
    let callee = null;
    if (calleePhone) callee = await userByPhone(calleePhone);
    const log = await CallLog.create({
      caller: caller._id,
      callee: callee ? callee._id : null,
      group: groupId || null,
      type,
      status: 'initiated',
      mesiboCallId: (mesiboCallId || '').toString().trim(),
    });
    res.status(201).json({
      success: true,
      callLog: {
        id: log._id.toString(),
        type: log.type,
        status: log.status,
        startedAt: log.startedAt,
        mesiboCallId: log.mesiboCallId,
      },
    });
  } catch (e) {
    logger.errorRequest(req, 'Call start', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Kết thúc cuộc gọi (cập nhật log).
 * Body: { callLogId, status?: 'answered'|'missed'|'rejected'|'ended'|'failed', durationSeconds? }
 */
router.post('/end', async (req, res) => {
  try {
    const { callLogId, status, durationSeconds } = req.body || {};
    if (!callLogId) {
      return res.status(400).json({ success: false, error: 'MISSING_CALL_LOG_ID' });
    }
    const log = await CallLog.findById(callLogId);
    if (!log) {
      return res.status(404).json({ success: false, error: 'CALL_LOG_NOT_FOUND' });
    }
    const update = { endedAt: new Date() };
    if (status && ['answered', 'missed', 'rejected', 'ended', 'failed'].includes(status)) {
      update.status = status;
    } else {
      update.status = 'ended';
    }
    if (durationSeconds != null && !Number.isNaN(Number(durationSeconds))) {
      update.durationSeconds = Number(durationSeconds);
    }
    if (update.status === 'answered') {
      update.answeredAt = update.answeredAt || new Date();
    }
    await CallLog.findByIdAndUpdate(callLogId, { $set: update });
    res.json({ success: true, message: 'Đã cập nhật cuộc gọi' });
  } catch (e) {
    logger.errorRequest(req, 'Call end', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Lịch sử cuộc gọi.
 * Query: phone, limit?, skip?
 */
router.get('/history', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const user = await userByPhone(phone);
    if (!user) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const limit = Math.min(parseInt(req.query.limit, 10) || 50, 100);
    const skip = parseInt(req.query.skip, 10) || 0;
    const list = await CallLog.find({
      $or: [{ caller: user._id }, { callee: user._id }],
    })
      .sort({ startedAt: -1 })
      .skip(skip)
      .limit(limit)
      .populate('caller', 'phone name image')
      .populate('callee', 'phone name image')
      .lean();
    res.json({
      success: true,
      calls: list.map((c) => ({
        id: c._id.toString(),
        type: c.type,
        status: c.status,
        startedAt: c.startedAt,
        answeredAt: c.answeredAt,
        endedAt: c.endedAt,
        durationSeconds: c.durationSeconds,
        caller: c.caller ? { id: c.caller._id.toString(), phone: c.caller.phone, name: c.caller.name, image: c.caller.image } : null,
        callee: c.callee ? { id: c.callee._id.toString(), phone: c.callee.phone, name: c.callee.name, image: c.callee.image } : null,
      })),
    });
  } catch (e) {
    logger.errorRequest(req, 'Call history', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

module.exports = router;
