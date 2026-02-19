const mongoose = require('mongoose');

const MEMBER_ROLE = ['admin', 'member'];

const groupMemberSchema = new mongoose.Schema(
  {
    group: { type: mongoose.Schema.Types.ObjectId, ref: 'Group', required: true },
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    role: {
      type: String,
      enum: MEMBER_ROLE,
      default: 'member',
    },
    joinedAt: { type: Date, default: Date.now },
  },
  { timestamps: true }
);

groupMemberSchema.index({ group: 1, user: 1 }, { unique: true });
groupMemberSchema.index({ user: 1 });

module.exports = mongoose.model('GroupMember', groupMemberSchema);
module.exports.MEMBER_ROLE = MEMBER_ROLE;
