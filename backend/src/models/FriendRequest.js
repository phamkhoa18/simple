const mongoose = require('mongoose');

const FRIEND_REQUEST_STATUS = ['pending', 'accepted', 'rejected'];

const friendRequestSchema = new mongoose.Schema(
  {
    fromUser: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    toUser: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    status: { type: String, enum: FRIEND_REQUEST_STATUS, default: 'pending' },
    message: { type: String, trim: true, default: '' },
  },
  { timestamps: true }
);

friendRequestSchema.index({ fromUser: 1, toUser: 1 }, { unique: true });
friendRequestSchema.index({ toUser: 1, status: 1 });
friendRequestSchema.index({ fromUser: 1, status: 1 });

module.exports = mongoose.model('FriendRequest', friendRequestSchema);
module.exports.FRIEND_REQUEST_STATUS = FRIEND_REQUEST_STATUS;
