const axios = require('axios');
const config = require('../config');
const logger = require('../logger');

const MESIBO_URL = config.mesibo.apiUrl;
const APP_TOKEN = config.mesibo.appToken;
const APP_ID = config.mesibo.appId;
const TOKEN_EXPIRY = config.mesibo.tokenExpiry;

/**
 * Gọi Mesibo Backend API (chỉ gọi từ server, không expose app token ra client).
 * @param {Object} body - Body JSON (op, token, user, ...)
 * @returns {Promise<Object>} Response từ Mesibo
 */
async function mesiboApi(body) {
  const payload = { ...body, token: APP_TOKEN };
  const { data } = await axios.post(MESIBO_URL, payload, {
    headers: { 'Content-Type': 'application/json' },
    timeout: 10000,
  });
  return data;
}

/**
 * Tạo hoặc cập nhật user Mesibo và lấy access token cho client (chat, call, video).
 * address phải chuẩn E.164 (chỉ số, có mã quốc gia) để chat real-time khớp giữa 2 client.
 * @param {string} address - Định danh user (SĐT đã normalize, ví dụ 84901234567)
 * @param {string} [name] - Tên hiển thị
 * @param {string} [appId] - App ID cho token (mặc định config)
 * @returns {Promise<{uid: number, address: string, token: string}>}
 */
async function getOrCreateUser(address, name, appId = APP_ID) {
  const appIdStr = typeof appId === 'string' && appId && !/^\d+$/.test(appId)
    ? appId
    : APP_ID;
  const normalizedAddress = String(address).trim().replace(/\D/g, '');
  const finalAddress = normalizedAddress || String(address).trim();
  const userPayload = {
    address: finalAddress,
    name: name || address,
    token: {
      appid: appIdStr,
      expiry: TOKEN_EXPIRY,
    },
  };

  const res = await mesiboApi({
    op: 'useradd',
    user: userPayload,
  });

  if (!res.result || !res.user) {
    logger.error('Mesibo useradd failed', { response: res });
    const err = new Error(res.cause || res.error || 'Mesibo useradd failed');
    err.code = res.error;
    err.mesiboResponse = res;
    throw err;
  }

  return {
    uid: res.user.uid,
    address: res.user.address || finalAddress,
    token: res.user.token,
  };
}

/**
 * Cập nhật thông tin user (profile) trên Mesibo.
 */
async function updateUser(uidOrAddress, profile) {
  const user = typeof uidOrAddress === 'number'
    ? { uid: uidOrAddress }
    : { address: String(uidOrAddress) };
  const res = await mesiboApi({
    op: 'userset',
    user: { ...user, profile },
  });
  if (!res.result) {
    logger.error('Mesibo userset failed', { response: res });
    const err = new Error(res.cause || res.error || 'Mesibo userset failed');
    err.code = res.error;
    throw err;
  }
  return res;
}

/**
 * Xóa user (logout / thu hồi token có thể dùng userset token.remove).
 */
async function deleteUser(uid) {
  const res = await mesiboApi({ op: 'userdel', user: { uid } });
  return res.result === true;
}

module.exports = {
  mesiboApi,
  getOrCreateUser,
  updateUser,
  deleteUser,
};
