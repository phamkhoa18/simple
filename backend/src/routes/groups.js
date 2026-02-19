const express = require('express');
const router = express.Router();
const User = require('../models/User');
const Group = require('../models/Group');
const GroupMember = require('../models/GroupMember');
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
 * Tạo nhóm.
 * Body: { name, description?, image?, createdByPhone }
 */
router.post('/', async (req, res) => {
  try {
    const { name, description, image, createdByPhone } = req.body || {};
    const creator = await userByPhone(createdByPhone);
    if (!creator) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND', message: 'Người tạo không tồn tại' });
    }
    if (!name || !String(name).trim()) {
      return res.status(400).json({ success: false, error: 'MISSING_NAME', message: 'Cần nhập tên nhóm' });
    }
    const group = await Group.create({
      name: String(name).trim(),
      description: (description || '').trim(),
      image: (image || '').trim(),
      createdBy: creator._id,
    });
    await GroupMember.create({ group: group._id, user: creator._id, role: 'admin' });
    const populated = await Group.findById(group._id).populate('createdBy').lean();
    res.status(201).json({
      success: true,
      group: {
        id: populated._id.toString(),
        name: populated.name,
        description: populated.description || '',
        image: populated.image || '',
        createdBy: toUserBrief(populated.createdBy),
        mesiboGroupId: populated.mesiboGroupId,
        mesiboGroupAddress: populated.mesiboGroupAddress || '',
        createdAt: populated.createdAt,
      },
    });
  } catch (e) {
    logger.errorRequest(req, 'Create group', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Danh sách nhóm của user.
 * Query: phone
 */
router.get('/', async (req, res) => {
  try {
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const memberships = await GroupMember.find({ user: me._id }).populate('group').lean();
    const groups = [];
    for (const m of memberships) {
      if (!m.group) continue;
      const memberCount = await GroupMember.countDocuments({ group: m.group._id });
      const createdBy = await User.findById(m.group.createdBy).lean();
      groups.push({
        id: m.group._id.toString(),
        name: m.group.name,
        description: m.group.description || '',
        image: m.group.image || '',
        createdBy: toUserBrief(createdBy),
        mesiboGroupId: m.group.mesiboGroupId,
        mesiboGroupAddress: m.group.mesiboGroupAddress || '',
        myRole: m.role,
        memberCount,
        createdAt: m.group.createdAt,
      });
    }
    res.json({ success: true, groups });
  } catch (e) {
    logger.errorRequest(req, 'List groups', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Chi tiết nhóm + danh sách thành viên.
 * Params: id (groupId)
 * Query: phone (để kiểm tra quyền)
 */
router.get('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    const phone = (req.query.phone || req.query.address || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const group = await Group.findById(id).populate('createdBy').lean();
    if (!group) {
      return res.status(404).json({ success: false, error: 'GROUP_NOT_FOUND' });
    }
    const myMember = await GroupMember.findOne({ group: id, user: me._id });
    if (!myMember) {
      return res.status(403).json({ success: false, error: 'NOT_MEMBER', message: 'Bạn không ở trong nhóm này' });
    }
    const members = await GroupMember.find({ group: id }).populate('user').lean();
    res.json({
      success: true,
      group: {
        id: group._id.toString(),
        name: group.name,
        description: group.description || '',
        image: group.image || '',
        createdBy: toUserBrief(group.createdBy),
        mesiboGroupId: group.mesiboGroupId,
        mesiboGroupAddress: group.mesiboGroupAddress || '',
        createdAt: group.createdAt,
      },
      members: members.map((m) => ({
        user: toUserBrief(m.user),
        role: m.role,
        joinedAt: m.joinedAt,
      })),
    });
  } catch (e) {
    logger.errorRequest(req, 'Get group', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Thêm thành viên vào nhóm.
 * Params: id (groupId)
 * Body: { phone (admin), newMemberPhone }
 */
router.post('/:id/members', async (req, res) => {
  try {
    const { id } = req.params;
    const { phone, newMemberPhone } = req.body || {};
    const admin = await userByPhone(phone);
    const newUser = await userByPhone(newMemberPhone);
    if (!admin || !newUser) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const group = await Group.findById(id);
    if (!group) {
      return res.status(404).json({ success: false, error: 'GROUP_NOT_FOUND' });
    }
    const adminMember = await GroupMember.findOne({ group: id, user: admin._id });
    if (!adminMember || adminMember.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'FORBIDDEN', message: 'Chỉ admin mới thêm được thành viên' });
    }
    const existing = await GroupMember.findOne({ group: id, user: newUser._id });
    if (existing) {
      return res.status(400).json({ success: false, error: 'ALREADY_MEMBER', message: 'Đã là thành viên' });
    }
    await GroupMember.create({ group: group._id, user: newUser._id, role: 'member' });
    res.json({ success: true, message: 'Đã thêm thành viên' });
  } catch (e) {
    logger.errorRequest(req, 'Add member', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

/**
 * Rời nhóm / xóa thành viên.
 * Params: id (groupId), userId (member to remove - or self to leave)
 * Body: phone (current user)
 */
router.delete('/:id/members/:userId', async (req, res) => {
  try {
    const { id, userId } = req.params;
    const phone = (req.body.phone || req.query.phone || '').toString().trim();
    const me = await userByPhone(phone);
    if (!me) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const group = await Group.findById(id);
    if (!group) {
      return res.status(404).json({ success: false, error: 'GROUP_NOT_FOUND' });
    }
    const targetUser = await User.findById(userId);
    if (!targetUser) {
      return res.status(400).json({ success: false, error: 'USER_NOT_FOUND' });
    }
    const myMember = await GroupMember.findOne({ group: id, user: me._id });
    if (!myMember) {
      return res.status(403).json({ success: false, error: 'NOT_MEMBER' });
    }
    const targetMember = await GroupMember.findOne({ group: id, user: targetUser._id });
    if (!targetMember) {
      return res.status(400).json({ success: false, error: 'NOT_MEMBER', message: 'Người này không ở trong nhóm' });
    }
    if (me._id.toString() === userId) {
      await GroupMember.deleteOne({ _id: targetMember._id });
      return res.json({ success: true, message: 'Đã rời nhóm' });
    }
    if (myMember.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'FORBIDDEN', message: 'Chỉ admin mới xóa thành viên' });
    }
    await GroupMember.deleteOne({ _id: targetMember._id });
    res.json({ success: true, message: 'Đã xóa thành viên' });
  } catch (e) {
    logger.errorRequest(req, 'Remove member', e);
    res.status(500).json({ success: false, error: 'SERVER_ERROR', message: e.message });
  }
});

module.exports = router;
