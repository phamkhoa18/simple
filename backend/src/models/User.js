const mongoose = require('mongoose');

const userSchema = new mongoose.Schema(
  {
    phone: { type: String, required: true, unique: true, trim: true },
    password: { type: String, trim: true, default: '' },
    name: { type: String, trim: true, default: '' },
    status: { type: String, trim: true, default: '' },
    image: { type: String, trim: true, default: '' },
    mesiboUid: { type: Number, default: null },
    mesiboAddress: { type: String, trim: true, default: '' },
    lastSeen: { type: Date, default: null },
    isOnline: { type: Boolean, default: false },
  },
  { timestamps: true }
);

userSchema.index({ phone: 1 }, { unique: true });
userSchema.index({ mesiboUid: 1 });
userSchema.index({ mesiboAddress: 1 });

module.exports = mongoose.model('User', userSchema);
