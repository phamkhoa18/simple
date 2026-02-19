const mongoose = require('mongoose');

const groupSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true },
    description: { type: String, trim: true, default: '' },
    image: { type: String, trim: true, default: '' },
    createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    mesiboGroupId: { type: Number, default: null },
    mesiboGroupAddress: { type: String, trim: true, default: '' },
  },
  { timestamps: true }
);

groupSchema.index({ mesiboGroupId: 1 });
groupSchema.index({ createdBy: 1 });

module.exports = mongoose.model('Group', groupSchema);
