const multer = require('multer');
const AppError = require('../utils/AppError');

const MAX_FILE_SIZE_BYTES = 8 * 1024 * 1024; // 8 MB
const ALLOWED_MIME_TYPES = new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp']);

function hasValidImageMagicBytes(buffer) {
  if (!buffer || buffer.length < 12) return false;

  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return true;
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47 &&
    buffer[4] === 0x0d &&
    buffer[5] === 0x0a &&
    buffer[6] === 0x1a &&
    buffer[7] === 0x0a
  ) {
    return true;
  }

  // WebP: RIFF....WEBP
  if (
    buffer.subarray(0, 4).toString('ascii') === 'RIFF' &&
    buffer.subarray(8, 12).toString('ascii') === 'WEBP'
  ) {
    return true;
  }

  return false;
}

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: MAX_FILE_SIZE_BYTES,
    files: 1,
  },
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_MIME_TYPES.has(file.mimetype)) {
      return cb(
        new AppError(
          'Invalid image format. Only JPEG, PNG, and WebP images are allowed.',
          400,
          'INVALID_IMAGE_TYPE'
        )
      );
    }
    return cb(null, true);
  },
});

const uploadEntry = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: MAX_FILE_SIZE_BYTES,
    files: 6,
  },
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED_MIME_TYPES.has(file.mimetype)) {
      return cb(
        new AppError(
          'Invalid image format. Only JPEG, PNG, and WebP images are allowed.',
          400,
          'INVALID_IMAGE_TYPE'
        )
      );
    }
    return cb(null, true);
  },
});

function validateUploadedImage(req, _res, next) {
  if (!req.file || !req.file.buffer) {
    return next(
      new AppError('Meter photograph is required.', 400, 'PHOTO_REQUIRED')
    );
  }
  if (!hasValidImageMagicBytes(req.file.buffer)) {
    return next(
      new AppError(
        'Uploaded file is not a valid JPEG, PNG, or WebP image.',
        400,
        'INVALID_IMAGE_CONTENT'
      )
    );
  }
  return next();
}

function validateEntryImages(req, _res, next) {
  const mainPhoto = req.files && req.files.photo && req.files.photo[0];
  if (!mainPhoto || !mainPhoto.buffer) {
    return next(
      new AppError('Meter photograph is required.', 400, 'PHOTO_REQUIRED')
    );
  }
  if (!hasValidImageMagicBytes(mainPhoto.buffer)) {
    return next(
      new AppError(
        'Uploaded file is not a valid JPEG, PNG, or WebP image.',
        400,
        'INVALID_IMAGE_CONTENT'
      )
    );
  }
  const extraPhotos = (req.files && req.files.extraPhotos) || [];
  for (const extra of extraPhotos) {
    if (!extra.buffer || !hasValidImageMagicBytes(extra.buffer)) {
      return next(
        new AppError(
          'All slip/extra photos must be valid JPEG, PNG, or WebP images.',
          400,
          'INVALID_IMAGE_CONTENT'
        )
      );
    }
  }
  req.file = mainPhoto;
  return next();
}

module.exports = {
  uploadSinglePhoto: upload.single('photo'),
  uploadEntryPhotos: uploadEntry.fields([
    { name: 'photo', maxCount: 1 },
    { name: 'extraPhotos', maxCount: 5 },
  ]),
  validateUploadedImage,
  validateEntryImages,
  hasValidImageMagicBytes,
  MAX_FILE_SIZE_BYTES,
};
