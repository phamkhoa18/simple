const mongoose = require('mongoose');

const messageSchema = new mongoose.Schema(
  {
    fromPhone: { type: String, required: true, trim: true },
    toPhone: { type: String, required: true, trim: true },
    text: { type: String, required: true, trim: true },
  },
  { timestamps: true }
);

messageSchema.index({ fromPhone: 1, toPhone: 1, createdAt: -1 });
messageSchema.index({ toPhone: 1, fromPhone: 1, createdAt: -1 });

module.exports = mongoose.model('Message', messageSchema);
