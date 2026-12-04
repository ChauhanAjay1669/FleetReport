const cloudinary = require('cloudinary').v2;
const { config } = require('../config/env');

let configured = false;

function ensureConfigured() {
  if (!configured) {
    if (
      !config.cloudinary.cloudName ||
      !config.cloudinary.apiKey ||
      !config.cloudinary.apiSecret
    ) {
      throw new Error('Cloudinary credentials are not configured');
    }
    cloudinary.config({
      cloud_name: config.cloudinary.cloudName,
      api_key: config.cloudinary.apiKey,
      api_secret: config.cloudinary.apiSecret,
      secure: true,
    });
    configured = true;
  }
}

function uploadBufferOnce(buffer, options) {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(options, (error, result) => {
      if (error) {
        return reject(error);
      }
      if (!result || !result.secure_url || !result.public_id) {
        return reject(new Error('Invalid Cloudinary upload response'));
      }
      return resolve({
        url: result.secure_url,
        publicId: result.public_id,
      });
    });
    stream.end(buffer);
  });
}

async function uploadMeterPhoto(buffer, folder = 'fleetreport/meters', maxRetries = 2) {
  ensureConfigured();
  let lastError;
  for (let attempt = 0; attempt <= maxRetries; attempt += 1) {
    try {
      return await uploadBufferOnce(buffer, {
        folder,
        resource_type: 'image',
        allowed_formats: ['jpg', 'jpeg', 'png', 'webp'],
        transformation: [{ quality: 'auto:good', fetch_format: 'auto' }],
      });
    } catch (err) {
      lastError = err;
    }
  }
  throw lastError;
}

async function deleteMeterPhoto(publicId) {
  if (!publicId) return;
  try {
    ensureConfigured();
    await cloudinary.uploader.destroy(publicId, { resource_type: 'image' });
  } catch {
    // Best-effort cleanup; do not mask primary error.
  }
}

module.exports = {
  uploadMeterPhoto,
  deleteMeterPhoto,
};
