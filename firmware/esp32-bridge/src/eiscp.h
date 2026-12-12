// Minimal eISCP framing for the ESP32 bridge (mirrors packages/eiscp).
#pragma once
#include <Arduino.h>

namespace eiscp {

constexpr uint16_t kPort = 60128;

// Builds an eISCP packet for an ISCP command such as "PWR01".
inline size_t encode(const String& cmd, uint8_t* out, size_t cap, char unit = '1') {
  const size_t dataLen = cmd.length() + 3;  // "!" + unit + cmd + "\r"
  const size_t total = 16 + dataLen;
  if (total > cap) return 0;
  memcpy(out, "ISCP", 4);
  out[4] = 0; out[5] = 0; out[6] = 0; out[7] = 16;
  out[8] = (dataLen >> 24) & 0xFF; out[9] = (dataLen >> 16) & 0xFF;
  out[10] = (dataLen >> 8) & 0xFF; out[11] = dataLen & 0xFF;
  out[12] = 1; out[13] = 0; out[14] = 0; out[15] = 0;
  out[16] = '!'; out[17] = unit;
  memcpy(out + 18, cmd.c_str(), cmd.length());
  out[18 + cmd.length()] = '\r';
  return total;
}

// Streaming decoder: feed bytes, get callbacks with "PWR01"-style messages.
class Decoder {
 public:
  template <typename F>
  void feed(const uint8_t* data, size_t len, F onMessage) {
    for (size_t i = 0; i < len; i++) {
      if (_len >= sizeof(_buf)) _len = 0;  // Overflow: drop and resync.
      _buf[_len++] = data[i];
    }
    size_t off = 0;
    while (true) {
      // Find magic.
      size_t start = off;
      while (start + 3 < _len && memcmp(_buf + start, "ISCP", 4) != 0) start++;
      if (start + 3 >= _len) {
        // Keep the last 3 bytes: they may be the start of a split magic.
        size_t keep = _len > 3 ? _len - 3 : 0;
        if (keep > off) off = keep;
        break;
      }
      off = start;
      if (_len - off < 16) break;
      uint32_t hdr = (uint32_t)_buf[off + 4] << 24 | (uint32_t)_buf[off + 5] << 16 |
                     (uint32_t)_buf[off + 6] << 8 | _buf[off + 7];
      uint32_t dlen = (uint32_t)_buf[off + 8] << 24 | (uint32_t)_buf[off + 9] << 16 |
                      (uint32_t)_buf[off + 10] << 8 | _buf[off + 11];
      if (hdr < 16 || hdr > 64 || dlen > 1024) { off += 4; continue; }
      if (_len - off < hdr + dlen) break;
      const char* p = (const char*)_buf + off + hdr;
      if (dlen >= 3 && p[0] == '!') {
        String msg;
        msg.reserve(dlen);
        for (uint32_t k = 2; k < dlen; k++) {
          char c = p[k];
          if (c == 0x1A || c == '\r' || c == '\n' || c == 0) break;
          msg += c;
        }
        if (msg.length() >= 3) onMessage(msg);
      }
      off += hdr + dlen;
    }
    if (off > 0) {
      memmove(_buf, _buf + off, _len - off);
      _len -= off;
    }
  }

 private:
  uint8_t _buf[2048];
  size_t _len = 0;
};

// Only forward plain ISCP commands: 3 upper-case/digit chars + printable args.
inline bool validCommand(const String& s) {
  if (s.length() < 3 || s.length() > 83) return false;
  for (size_t i = 0; i < s.length(); i++) {
    char c = s[i];
    if (i < 3 && !((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))) return false;
    if (c < 0x20 || c > 0x7E) return false;
  }
  return true;
}

}  // namespace eiscp
