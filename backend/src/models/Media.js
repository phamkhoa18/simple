const mongoose = require('mongoose');

const MEDIA_TYPE = ['image', 'video', 'file'];
const MEDIA_SCOPE = ['chat', 'group', 'profile', 'avatar'];

const mediaSchema = new mongoose.Schema(
  {
    uploadedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    type: { type: String, enum: MEDIA_TYPE, required: true },
    scope: { type: String, enum: MEDIA_SCOPE, default: 'chat' },
    path: { type: String, required: true, trim: true },
    url: { type: String, trim: true, default: '' },
    thumbnailPath: { type: String, trim: true, default: '' },
    thumbnailUrl: { type: String, trim: true, default: '' },
    filename: { type: String, trim: true, default: '' },
    originalName: { type: String, trim: true, default: '' },
    size: { type: Number, default: 0 },
    mimeType: { type: String, trim: true, default: '' },
    duration: { type: Number, default: 0 },
    width: { type: Number, default: null },
    height: { type: Number, default: null },
    peerId: { type: String, trim: true, default: '' },
    groupId: { type: mongoose.Schema.Types.ObjectId, ref: 'Group', default: null },
    mesiboMessageId: { type: Number, default: null },
  },
  { timestamps: true }
);

mediaSchema.index({ uploadedBy: 1, createdAt: -1 });
mediaSchema.index({ type: 1 });
mediaSchema.index({ scope: 1 });

module.exports = mongoose.model('Media', mediaSchema);
module.exports.MEDIA_TYPE = MEDIA_TYPE;
module.exports.MEDIA_SCOPE = MEDIA_SCOPE;
