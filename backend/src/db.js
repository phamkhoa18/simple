const mongoose = require('mongoose');
const config = require('./config');
const logger = require('./logger');

let connected = false;

async function connect() {
  if (connected) return;
  await mongoose.connect(config.mongodbUri);
  connected = true;
  logger.log('INFO', 'MongoDB đã kết nối:', config.mongodbUri);
}

module.exports = { connect, mongoose };
