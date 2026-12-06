import 'package:path/path.dart' as p;

const _mimes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'heic': 'image/heic',
  'svg': 'image/svg+xml',
  'tif': 'image/tiff',
  'tiff': 'image/tiff',
  'pdf': 'application/pdf',
  'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'odt': 'application/vnd.oasis.opendocument.text',
  'ods': 'application/vnd.oasis.opendocument.spreadsheet',
  'txt': 'text/plain',
  'csv': 'text/csv',
  'json': 'application/json',
  'xml': 'application/xml',
  'md': 'text/markdown',
  'rtf': 'application/rtf',
  'html': 'text/html',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'ogg': 'audio/ogg',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'opus': 'audio/opus',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'avi': 'video/x-msvideo',
  'mkv': 'video/x-matroska',
  'webm': 'video/webm',
  '3gp': 'video/3gpp',
  'zip': 'application/zip',
  'rar': 'application/vnd.rar',
  '7z': 'application/x-7z-compressed',
  'tar': 'application/x-tar',
  'gz': 'application/gzip',
};

String mimeFromName(String name) =>
    _mimes[p.extension(name).toLowerCase().replaceAll('.', '')] ?? 'application/octet-stream';

/// Storage category (sub-folder of media/).
String categoryOf(String mime) {
  if (mime.startsWith('image/')) return 'images';
  if (mime.startsWith('audio/')) return 'audio';
  if (mime.startsWith('video/')) return 'video';
  if (const {
    'application/zip',
    'application/vnd.rar',
    'application/x-7z-compressed',
    'application/x-tar',
    'application/gzip',
  }.contains(mime)) {
    return 'archives';
  }
  if (mime == 'application/octet-stream') return 'attachments';
  return 'documents';
}

bool _starts(List<int> h, List<int> sig, [int at = 0]) {
  if (h.length < at + sig.length) return false;
  for (var i = 0; i < sig.length; i++) {
    if (h[at + i] != sig[i]) return false;
  }
  return true;
}

/// Identifies well-known content signatures ("magic numbers").
/// Returns null when unknown (plain text, proprietary formats...).
String? sniffSignature(List<int> h) {
  if (_starts(h, [0x4D, 0x5A])) return 'executable'; // MZ (Windows PE)
  if (_starts(h, [0x7F, 0x45, 0x4C, 0x46])) return 'executable'; // ELF
  if (_starts(h, [0xCA, 0xFE, 0xBA, 0xBE]) || _starts(h, [0xCF, 0xFA, 0xED, 0xFE])) {
    return 'executable'; // Mach-O
  }
  if (_starts(h, [0x25, 0x50, 0x44, 0x46])) return 'application/pdf';
  if (_starts(h, [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (_starts(h, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (_starts(h, [0x47, 0x49, 0x46, 0x38])) return 'image/gif';
  if (_starts(h, [0x50, 0x4B, 0x03, 0x04])) return 'zip-container';
  if (_starts(h, [0x52, 0x49, 0x46, 0x46]) && _starts(h, [0x57, 0x45, 0x42, 0x50], 8)) {
    return 'image/webp';
  }
  if (_starts(h, [0x1F, 0x8B])) return 'application/gzip';
  return null;
}

/// Is the detected content plausible for the declared MIME type?
bool signatureCompatible(String declared, String detected) {
  if (detected == declared) return true;
  if (detected == 'zip-container') {
    // Office Open XML, OpenDocument, jar/apk, zip are all zip containers.
    return declared == 'application/zip' ||
        declared.contains('openxmlformats') ||
        declared.contains('opendocument');
  }
  if (declared == 'application/octet-stream') return true;
  return false;
}
