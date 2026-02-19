/**
 * Logger đơn giản: mọi lỗi backend đều log ra console (message + stack) để dễ debug.
 */
function timestamp() {
  return new Date().toISOString();
}

function log(level, ...args) {
  const prefix = `[Backend ${timestamp()}] [${level}]`;
  console.log(prefix, ...args);
}

function error(msg, err) {
  const prefix = `[Backend ${timestamp()}] [ERROR]`;
  console.error(prefix, msg);
  if (err) {
    if (typeof err === 'object' && err.stack) {
      console.error(prefix, err.stack);
    } else if (typeof err === 'object') {
      try {
        const s = JSON.stringify(err);
        console.error(prefix, s.length > 800 ? s.slice(0, 800) + '...' : s);
      } catch (_) {
        console.error(prefix, String(err));
      }
    } else if (err != null) {
      console.error(prefix, String(err));
    }
  }
}

/** Log lỗi từ middleware/route: req info + error. */
function errorRequest(req, msg, err) {
  const method = req.method || '?';
  const path = (req.originalUrl || req.url || '').split('?')[0];
  error(`${method} ${path} – ${msg}`, err);
}

module.exports = {
  log,
  error,
  errorRequest,
};
