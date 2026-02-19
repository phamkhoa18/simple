const mongoose = require('mongoose');

const CALL_TYPE = ['voice', 'video'];
const CALL_STATUS = ['initiated', 'ringing', 'answered', 'missed', 'rejected', 'ended', 'failed'];

const callLogSchema = new mongoose.Schema(
  {
    caller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    callee: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    group: { type: mongoose.Schema.Types.ObjectId, ref: 'Group', default: null },
    type: { type: String, enum: CALL_TYPE, required: true },
    status: { type: String, enum: CALL_STATUS, default: 'initiated' },
    startedAt: { type: Date, default: Date.now },
    answeredAt: { type: Date, default: null },
    endedAt: { type: Date, default: null },
    durationSeconds: { type: Number, default: 0 },
    mesiboCallId: { type: String, trim: true, default: '' },
  },
  { timestamps: true }
);

callLogSchema.index({ caller: 1, startedAt: -1 });
callLogSchema.index({ callee: 1, startedAt: -1 });
callLogSchema.index({ group: 1, startedAt: -1 });

module.exports = mongoose.model('CallLog', callLogSchema);
module.exports.CALL_TYPE = CALL_TYPE;
module.exports.CALL_STATUS = CALL_STATUS;
