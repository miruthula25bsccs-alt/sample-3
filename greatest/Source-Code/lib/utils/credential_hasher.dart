import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Pure-Dart credential hashing and secure token utilities.
///
/// Uses FIPS 180-4 SHA-256 with CSPRNG per-user salts, iterative key
/// stretching, and constant-time equality comparison without requiring extra
/// external packages. All bitwise math is masked to 32 bits so output matches
/// identically across Android/iOS VM and Web (Dart2JS/WASM).
abstract final class CredentialHasher {
  static const int defaultIterations = 4096;
  static const int saltLengthBytes = 16;
  static const int tokenLengthBytes = 32;
  static const String algorithmTag = 'sha256';

  static final Random _secureRandom = Random.secure();

  // First 32 bits of the fractional parts of the cube roots of the first 64 primes.
  static const List<int> _k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  // Initial hash values (first 32 bits of fractional parts of sqrt of first 8 primes).
  static const List<int> _h0 = <int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];

  /// Generates a cryptographically strong random hex string.
  static String generateRandomHex(int byteLength) {
    final bytes = Uint8List(byteLength);
    for (var i = 0; i < byteLength; i++) {
      bytes[i] = _secureRandom.nextInt(256);
    }
    return _bytesToHex(bytes);
  }

  /// Generates a URL-safe cryptographically strong random session token.
  static String generateSessionToken() {
    final bytes = Uint8List(tokenLengthBytes);
    for (var i = 0; i < tokenLengthBytes; i++) {
      bytes[i] = _secureRandom.nextInt(256);
    }
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Returns a modular record string: `sha256$<iterations>$<saltHex>$<digestHex>`.
  static String hashPassword(
    String password, {
    String? saltHex,
    int iterations = defaultIterations,
  }) {
    final salt = saltHex ?? generateRandomHex(saltLengthBytes);
    final saltBytes = _hexToBytes(salt);
    final passwordBytes = utf8.encode(password);
    final digest = _stretchKey(passwordBytes, saltBytes, iterations);
    return '$algorithmTag\$$iterations\$$salt\$${_bytesToHex(digest)}';
  }

  /// Verifies [password] against a stored modular record in constant time.
  static bool verifyPassword(String password, String storedRecord) {
    final parts = storedRecord.split(r'$');
    if (parts.length != 4 || parts[0] != algorithmTag) {
      return false;
    }

    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) {
      return false;
    }

    final saltHex = parts[2];
    final expectedHex = parts[3];
    if (saltHex.isEmpty || expectedHex.length != 64 || saltHex.length.isOdd) {
      return false;
    }

    try {
      final saltBytes = _hexToBytes(saltHex);
      final expectedBytes = _hexToBytes(expectedHex);
      final candidateBytes = _stretchKey(
        utf8.encode(password),
        saltBytes,
        iterations,
      );
      return constantTimeBytesEqual(candidateBytes, expectedBytes);
    } on FormatException {
      return false;
    }
  }

  /// Returns the SHA-256 hex digest for an arbitrary UTF-8 string.
  static String sha256Hex(String input) {
    return _bytesToHex(sha256Bytes(utf8.encode(input)));
  }

  /// Computes the SHA-256 digest of [message] per FIPS 180-4.
  static Uint8List sha256Bytes(List<int> message) {
    final msgLen = message.length;
    final bitLen = msgLen * 8;

    // Pad with 0x80, then 0x00 bytes until length ≡ 56 (mod 64), plus 8-byte length.
    final rem = (msgLen + 9) % 64;
    final padZeros = rem == 0 ? 0 : 64 - rem;
    final padded = Uint8List(msgLen + 1 + padZeros + 8);
    padded.setRange(0, msgLen, message);
    padded[msgLen] = 0x80;

    // Write 64-bit big-endian bit length without assuming 64-bit JS integers.
    final highBits = (bitLen ~/ 0x100000000) & 0xFFFFFFFF;
    final lowBits = bitLen & 0xFFFFFFFF;
    final lenOffset = padded.length - 8;
    padded[lenOffset] = (highBits >>> 24) & 0xFF;
    padded[lenOffset + 1] = (highBits >>> 16) & 0xFF;
    padded[lenOffset + 2] = (highBits >>> 8) & 0xFF;
    padded[lenOffset + 3] = highBits & 0xFF;
    padded[lenOffset + 4] = (lowBits >>> 24) & 0xFF;
    padded[lenOffset + 5] = (lowBits >>> 16) & 0xFF;
    padded[lenOffset + 6] = (lowBits >>> 8) & 0xFF;
    padded[lenOffset + 7] = lowBits & 0xFF;

    var h0 = _h0[0];
    var h1 = _h0[1];
    var h2 = _h0[2];
    var h3 = _h0[3];
    var h4 = _h0[4];
    var h5 = _h0[5];
    var h6 = _h0[6];
    var h7 = _h0[7];

    final w = Uint32List(64);

    for (var offset = 0; offset < padded.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] = ((padded[j] << 24) |
                (padded[j + 1] << 16) |
                (padded[j + 2] << 8) |
                padded[j + 3]) &
            0xFFFFFFFF;
      }

      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      var f = h5;
      var g = h6;
      var h = h7;

      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xFFFFFFFF) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xFFFFFFFF;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xFFFFFFFF;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xFFFFFFFF;
      }

      h0 = (h0 + a) & 0xFFFFFFFF;
      h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF;
      h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF;
      h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF;
      h7 = (h7 + h) & 0xFFFFFFFF;
    }

    final out = Uint8List(32);
    final words = <int>[h0, h1, h2, h3, h4, h5, h6, h7];
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      out[i * 4] = (word >>> 24) & 0xFF;
      out[i * 4 + 1] = (word >>> 16) & 0xFF;
      out[i * 4 + 2] = (word >>> 8) & 0xFF;
      out[i * 4 + 3] = word & 0xFF;
    }
    return out;
  }

  /// Constant-time comparison for two byte sequences.
  static bool constantTimeBytesEqual(List<int> a, List<int> b) {
    final maxLen = a.length > b.length ? a.length : b.length;
    var diff = a.length ^ b.length;
    for (var i = 0; i < maxLen; i++) {
      final byteA = i < a.length ? a[i] : 0;
      final byteB = i < b.length ? b[i] : 0;
      diff |= byteA ^ byteB;
    }
    return diff == 0;
  }

  /// Constant-time comparison for two strings encoded as UTF-8.
  static bool constantTimeEquals(String a, String b) {
    return constantTimeBytesEqual(utf8.encode(a), utf8.encode(b));
  }

  static Uint8List _stretchKey(
    List<int> passwordBytes,
    List<int> saltBytes,
    int iterations,
  ) {
    // Initial digest binds salt and password together.
    final initial = Uint8List(saltBytes.length + passwordBytes.length);
    initial.setRange(0, saltBytes.length, saltBytes);
    initial.setRange(saltBytes.length, initial.length, passwordBytes);
    var current = sha256Bytes(initial);

    // Reusable buffer: current(32) || salt || round(4)
    final buffer = Uint8List(32 + saltBytes.length + 4);
    buffer.setRange(32, 32 + saltBytes.length, saltBytes);
    final roundOffset = 32 + saltBytes.length;

    for (var round = 1; round < iterations; round++) {
      buffer.setRange(0, 32, current);
      buffer[roundOffset] = (round >>> 24) & 0xFF;
      buffer[roundOffset + 1] = (round >>> 16) & 0xFF;
      buffer[roundOffset + 2] = (round >>> 8) & 0xFF;
      buffer[roundOffset + 3] = round & 0xFF;
      current = sha256Bytes(buffer);
    }

    return current;
  }

  static int _rotr(int value, int bits) {
    final v = value & 0xFFFFFFFF;
    return ((v >>> bits) | ((v << (32 - bits)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  }

  static String _bytesToHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final byte in bytes) {
      sb.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Uint8List _hexToBytes(String hex) {
    if (hex.length.isOdd) {
      throw const FormatException('Hex string must have an even length.');
    }
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }
}
