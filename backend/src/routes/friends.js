const express = require('express');
const router = express.Router();
const mongoose = require('mongoose');
const User = require('../models/User');
const FriendRequest = require('../models/FriendRequest');
const Friend = require('../models/Friend');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

async function userByPhone(phone) {
  if (!phone || !String(phone).trim()) return null;
  const normalized = normalizePhone(String(phone).trim());
  return User.findOne({ phone: normalized || String(phone).trim() });
}

function toUserBrief(user) {
  if (!user) return null;
  return {
    id: user._id.toString(),
    phone: user.phone,
    name: user.name || '',
    status: user.status || '',
    image: user.image || '',
    mesiboUid: user.mesiboUid,
    mesiboAddress: user.mesiboAddress || '',
  };
}

/**
 * Gửi lời mời kết bạn.
 * Body: { fromPhone, toPhone, message? }
 */
router.post('/request', async (req, res) => {
  try {
    const { fromPhone, toPhone, message } = req.body || {};
    const from = await userByPhone(fromPhone);
    const to = await userByPhone(toPhone);
    if (!from) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Người gửi không tồn tại' });
    }
    if (!to) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Người nhận không tồn tại' });
    }
    if (from._id.equals(to._id)) {
      return res.status(400).json({ success: false, error: 'SAME_USER', message: 'Không thể gửi lời mời cho chính mình' });
    }
    const existing = await FriendRequest.findOne({
      $or: [
        { fromUser: from._id, toUser: to._id },
        { fromUser: to._id, toUser: from._id },
      ],
    });
    if (existing) {
      if (existing.status === 'pending') {
        return res.status(400).json({ success: false, error: 'ALREADY_SENT', message: 'Đã gửi lời mời trước đó' });
      }
      if (existing.status === 'accepted') {
        return res.status(400).json({ success: false, error: 'ALREADY_FRIENDS', message: 'Đã là bạn bè' });
      }
    }
    const u1 = from._id.toString() < to._id.toString() ? from._id : to._id;
    const u2 = from._id.toString() < to._id.toString() ? to._id : from._id;
    const existingFriend = await Friend.findOne({ user1: u1, user2: u2 });
    if (existingFriend) {
      return res.status(400).json({ success: false, error: 'ALREADY_FRIENDS', message: 'Đã là bạn bè' });
    }
    await FriendRequest.findOneAndUpdate(
      { fromUser: from._id, toUser: to._id },
      { status: 'pending', message: (message || '').trim(), updatedAt: new Date() },
      { upsert: true, new: true }
    );
    res.json({ success: true, message: 'Đã gửi lời mời kết bạn' });
  } catch (e) {
    logger.errorRequest(req, 'Friend request', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Chấp nhận lời mời kết bạn.
 * Body: { fromPhone, toPhone } (toPhone = người đang đăng nhập chấp nhận fromPhone)
 */
router.post('/accept', async (req, res) => {
  try {
    const { fromPhone, toPhone } = req.body || {};
    const from = await userByPhone(fromPhone);
    const to = await userByPhone(toPhone);
    if (!from || !to) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Không tìm thấy user' });
    }
    const request = await FriendRequest.findOne({ fromUser: from._id, toUser: to._id, status: 'pending' });
    if (!request) {
      return res.status(400).json({ success: false, error: 'NO_REQUEST', message: 'Không có lời mời nào' });
    }
    await FriendRequest.updateOne({ _id: request._id }, { status: 'accepted' });
    const u1 = from._id.toString() < to._id.toString() ? from._id : to._id;
    const u2 = from._id.toString() < to._id.toString() ? to._id : from._id;
    await Friend.findOneAndUpdate({ user1: u1, user2: u2 }, { user1: u1, user2: u2 }, { upsert: true });
    res.json({ success: true, message: 'Đã chấp nhận kết bạn' });
  } catch (e) {
    logger.errorRequest(req, 'Friend accept', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Từ chối lời mời kết bạn.
 * Body: { fromPhone, toPhone }
 */
router.post('/reject', async (req, res) => {
  try {
    const { fromPhone, toPhone } = req.body || {};
    const from = await userByPhone(fromPhone);
    const to = await userByPhone(toPhone);
    if (!from || !to) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    await FriendRequest.updateOne(
      { fromUser: from._id, toUser: to._id, status: 'pending' },
      { status: 'rejected' }
    );
    res.json({ success: true, message: 'Đã từ chối' });
  } catch (e) {
    logger.errorRequest(req, 'Friend reject', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Danh sách bạn bè.
 * Query: phone (user hiện tại)
 */
router.get('/', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Cần truyền phone' });
    }
    const list = await Friend.find({
      $or: [{ user1: me._id }, { user2: me._id }],
    })
      .populate('user1 user2')
      .lean();
    const friends = list.map((f) => {
      const u1 = f.user1 && f.user1._id ? f.user1._id.toString() : '';
      const meId = me._id.toString();
      const other = u1 === meId ? f.user2 : f.user1;
      return toUserBrief(other);
    }).filter(Boolean);
    res.json({ success: true, friends });
  } catch (e) {
    logger.errorRequest(req, 'Friends list', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Danh sách lời mời đã nhận (pending).
 * Query: phone
 */
router.get('/requests/received', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const list = await FriendRequest.find({ toUser: me._id, status: 'pending' })
      .populate('fromUser')
      .sort({ createdAt: -1 })
      .lean();
    const requests = list.map((r) => ({
      id: r._id.toString(),
      from: toUserBrief(r.fromUser),
      message: r.message || '',
      createdAt: r.createdAt,
    }));
    res.json({ success: true, requests });
  } catch (e) {
    logger.errorRequest(req, 'Friend requests received', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Danh sách lời mời đã gửi (pending).
 * Query: phone
 */
router.get('/requests/sent', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const list = await FriendRequest.find({ fromUser: me._id, status: 'pending' })
      .populate('toUser')
      .sort({ createdAt: -1 })
      .lean();
    const requests = list.map((r) => ({
      id: r._id.toString(),
      to: toUserBrief(r.toUser),
      message: r.message || '',
      createdAt: r.createdAt,
    }));
    res.json({ success: true, requests });
  } catch (e) {
    logger.errorRequest(req, 'Friend requests sent', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

module.exports = router;
