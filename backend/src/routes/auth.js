const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const mesibo = require('../services/mesibo');
const config = require('../config');
const User = require('../models/User');
const logger = require('../logger');
const { normalizePhone } = require('../utils/phone');

/** OTP mặc định để xác thực đăng ký (dev/test). */
const DEFAULT_OTP = '111111';

/** Mật khẩu: tối thiểu 6 ký tự, có chữ và số (chuẩn). */
const PASSWORD_MIN_LENGTH = 6;
const PASSWORD_REGEX = /^(?=.*[A-Za-z])(?=.*\d)[A-Za-z\d@$!%*#?&._-]{6,}$/;

function validatePassword(password) {
  const s = (password || '').toString().trim();
  if (s.length < PASSWORD_MIN_LENGTH) {
    return { ok: false, message: `Mật khẩu tối thiểu ${PASSWORD_MIN_LENGTH} ký tự` };
  }
  if (!PASSWORD_REGEX.test(s)) {
    return { ok: false, message: 'Mật khẩu cần có cả chữ và số' };
  }
  return { ok: true };
}

/**
 * Xác thực OTP – mặc định chấp nhận 111111.
 * Body: { phone, otp }
 */
router.post('/verify-otp', async (req, res) => {
  try {
    const { phone, otp } = req.body || {};
    const address = normalizePhone((phone || '').toString().trim());
    if (!address) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PHONE',
        message: 'Cần truyền phone',
      });
    }
    const otpStr = (otp || '').toString().trim();
    if (otpStr !== DEFAULT_OTP) {
      return res.status(400).json({
        success: false,
        error: 'INVALID_OTP',
        message: 'Mã OTP không đúng',
      });
    }
    res.json({ success: true, message: 'Xác thực OTP thành công' });
  } catch (e) {
    logger.errorRequest(req, 'Verify OTP', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.message,
    });
  }
});

/**
 * Đăng ký – OTP 111111, đặt mật khẩu (hash), lưu user MongoDB + Mesibo, trả token.
 * Body: { phone, otp, password, name? }
 */
router.post('/register', async (req, res) => {
  try {
    const { phone, otp, password, name } = req.body || {};
    const address = normalizePhone((phone || '').toString().trim());
    if (!address) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PHONE',
        message: 'Cần truyền số điện thoại',
      });
    }
    const otpStr = (otp || '').toString().trim();
    if (otpStr !== DEFAULT_OTP) {
      return res.status(400).json({
        success: false,
        error: 'INVALID_OTP',
        message: 'Mã OTP không đúng',
      });
    }
    const pwdCheck = validatePassword(password);
    if (!pwdCheck.ok) {
      return res.status(400).json({
        success: false,
        error: 'INVALID_PASSWORD',
        message: pwdCheck.message,
      });
    }

    const existing = await User.findOne({ phone: address });
    if (existing) {
      logger.log('WARN', 'Register: tài khoản đã tồn tại, phone=', address);
      return res.status(400).json({
        success: false,
        error: 'PHONE_EXISTS',
        message: 'Số điện thoại đã được đăng ký. Vui lòng đăng nhập.',
      });
    }

    const hashedPassword = await bcrypt.hash(password.trim(), 10);
    const mesiboUser = await mesibo.getOrCreateUser(address, (name || address).toString().trim());

    await User.create({
      phone: address,
      password: hashedPassword,
      name: (name || address).toString().trim(),
      mesiboUid: mesiboUser.uid,
      mesiboAddress: mesiboUser.address,
    });

    res.json({
      success: true,
      uid: mesiboUser.uid,
      address: mesiboUser.address,
      token: mesiboUser.token,
      appId: config.mesibo.appId,
      message: 'Đăng ký thành công',
    });
  } catch (e) {
    logger.errorRequest(req, 'Auth register', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.cause || e.message,
    });
  }
});

/**
 * Đăng nhập – phone + mật khẩu, kiểm tra hash, trả Mesibo token.
 * Body: { phone, password }
 */
router.post('/login', async (req, res) => {
  try {
    const { phone, password } = req.body || {};
    const address = normalizePhone((phone || '').toString().trim());
    if (!address) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PHONE',
        message: 'Cần truyền số điện thoại',
      });
    }
    const pwd = (password || '').toString().trim();
    if (!pwd) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PASSWORD',
        message: 'Cần nhập mật khẩu',
      });
    }

    const user = await User.findOne({ phone: address });
    if (!user) {
      logger.log('WARN', 'Login 401: user not found, phone=', address);
      return res.status(401).json({
        success: false,
        error: 'USER_NOT_FOUND',
        message: 'Số điện thoại chưa đăng ký. Vui lòng đăng ký trước.',
      });
    }
    if (!user.password || user.password.length === 0) {
      logger.log('WARN', 'Login 401: account has no password, phone=', address);
      return res.status(401).json({
        success: false,
        error: 'NO_PASSWORD',
        message: 'Tài khoản chưa có mật khẩu. Vui lòng đăng ký lại hoặc liên hệ hỗ trợ.',
      });
    }

    const match = await bcrypt.compare(pwd, user.password);
    if (!match) {
      logger.log('WARN', 'Login 401: wrong password, phone=', address);
      return res.status(401).json({
        success: false,
        error: 'INVALID_PASSWORD',
        message: 'Mật khẩu không đúng',
      });
    }

    const mesiboUser = await mesibo.getOrCreateUser(address, user.name || address);
    await User.findOneAndUpdate(
      { phone: address },
      { mesiboUid: mesiboUser.uid, mesiboAddress: mesiboUser.address },
      { new: true }
    );

    res.json({
      success: true,
      uid: mesiboUser.uid,
      address: mesiboUser.address,
      token: mesiboUser.token,
      appId: config.mesibo.appId,
    });
  } catch (e) {
    logger.errorRequest(req, 'Auth login', e);
    res.status(500).json({
      success: false,
      error: e.code || 'SERVER_ERROR',
      message: e.cause || e.message,
    });
  }
});

/**
 * Quên mật khẩu – đặt lại mật khẩu bằng OTP 111111.
 * Body: { phone, otp, newPassword }
 */
router.post('/reset-password', async (req, res) => {
  try {
    const { phone, otp, newPassword } = req.body || {};
    const address = normalizePhone((phone || '').toString().trim());
    if (!address) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_PHONE',
        message: 'Cần truyền số điện thoại',
      });
    }
    const otpStr = (otp || '').toString().trim();
    if (otpStr !== DEFAULT_OTP) {
      return res.status(400).json({
        success: false,
        error: 'INVALID_OTP',
        message: 'Mã OTP không đúng',
      });
    }
    const pwdCheck = validatePassword(newPassword);
    if (!pwdCheck.ok) {
      return res.status(400).json({
        success: false,
        error: 'INVALID_PASSWORD',
        message: pwdCheck.message,
      });
    }

    const user = await User.findOne({ phone: address });
    if (!user) {
      return res.status(404).json({
        success: false,
        error: 'USER_NOT_FOUND',
        message: 'Số điện thoại chưa đăng ký',
      });
    }

    const hashedPassword = await bcrypt.hash(newPassword.trim(), 10);
    await User.findOneAndUpdate(
      { phone: address },
      { $set: { password: hashedPassword } },
      { new: true }
    );

    res.json({
      success: true,
      message: 'Đặt lại mật khẩu thành công. Vui lòng đăng nhập.',
    });
  } catch (e) {
    logger.errorRequest(req, 'Reset password', e);
    res.status(500).json({
      success: false,
      error: 'SERVER_ERROR',
      message: e.cause || e.message,
    });
  }
});

/**
 * Lấy lại Mesibo token cho user đã có (theo SĐT/address).
 * Body: { address } hoặc { phone }
 */
router.post('/mesibo-token', async (req, res) => {
  try {
    const { address, phone } = req.body || {};
    const addr = normalizePhone((address || phone || '').toString().trim());
    if (!addr) {
      return res.status(400).json({
        success: false,
        error: 'MISSING_ADDRESS',
        message: 'Cần truyền address hoặc phone',
      });
    }

    const user = await mesibo.getOrCreateUser(addr);
    res.json({
      success: true,
      uid: user.uid,
      address: user.address,
      token: user.token,
      appId: config.mesibo.appId,
    });
  } catch (e) {
    logger.errorRequest(req, 'Mesibo token', e);
    res.status(500).json({
      success: false,
      error: e.code || 'MESIBO_ERROR',
      message: e.cause || e.message,
    });
  }
});

module.exports = router;
