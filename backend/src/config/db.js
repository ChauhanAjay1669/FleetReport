const mongoose = require('mongoose');
const { config } = require('./env');

async function connectDB() {
  if (!config.mongodbUri) {
    throw new Error('MONGODB_URI is not configured');
  }

  mongoose.set('strictQuery', true);
  await mongoose.connect(config.mongodbUri, {
    serverSelectionTimeoutMS: 10000,
  });
}

module.exports = { connectDB };
