#include "voice.h"

#include <SinricPro.h>
#include <SinricProSpeaker.h>

static VoiceConfig vc;
static SendFn sendCmd;
static bool enabled = false;
static bool connected = false;
static int curVolume = -1;
static bool curPower = false;

static SinricProSpeaker& speaker() { return SinricPro[vc.deviceId]; }

static String hex2(int v) {
  char b[3];
  snprintf(b, sizeof(b), "%02X", constrain(v, 0, 100));
  return String(b);
}

// Map an Alexa/Google input name to an Onkyo SLI code.
static String inputCode(String name) {
  name.toUpperCase();
  struct { const char* key; const char* code; } map[] = {
      {"SPOTIFY", ""}, {"MUSIC", ""},  // -> configured Spotify input
      {"BLU", "10"},   {"BD", "10"},   {"DVD", "10"},  {"CABLE", "01"}, {"SAT", "01"},
      {"GAME", "02"},  {"AUX", "03"},  {"PC", "05"},   {"COMPUTER", "05"},
      {"TV", "23"},    {"CD", "23"},   {"PHONO", "22"}, {"VINYL", "22"},
      {"AM", "25"},    {"FM", "24"},   {"TUNER", "24"}, {"RADIO", "24"},
      {"NET", "2B"},   {"USB", "29"},  {"DVR", "00"},  {"STB", "00"},
      {"PORT", "40"},
  };
  for (auto& m : map) {
    if (name.indexOf(m.key) >= 0) {
      return m.code[0] ? String(m.code) : vc.spotifyInput;
    }
  }
  return "";
}

void voiceBegin(const VoiceConfig& cfg, SendFn send) {
  vc = cfg;
  sendCmd = send;
  if (!vc.appKey.length() || !vc.appSecret.length() || !vc.deviceId.length()) return;
  enabled = true;

  SinricProSpeaker& spk = speaker();
  spk.onPowerState([](const String&, bool& on) {
    sendCmd(on ? "PWR01" : "PWR00");
    curPower = on;
    return true;
  });
  spk.onSetVolume([](const String&, int& v) {
    v = constrain(v, 0, vc.volumeCap);
    sendCmd("MVL" + hex2(v));
    curVolume = v;
    return true;
  });
  spk.onAdjustVolume([](const String&, int& delta, bool) {
    if (curVolume < 0) {
      // Unknown level: step with the receiver's own up/down.
      for (int i = 0; i < min(abs(delta), 10); i++) sendCmd(delta > 0 ? "MVLUP" : "MVLDOWN");
      delta = max(curVolume, 0);
      return true;
    }
    int v = constrain(curVolume + delta, 0, vc.volumeCap);
    sendCmd("MVL" + hex2(v));
    curVolume = v;
    delta = v;  // Sinric expects the resulting absolute volume back.
    return true;
  });
  spk.onMute([](const String&, bool& mute) {
    sendCmd(mute ? "AMT01" : "AMT00");
    return true;
  });
  spk.onSelectInput([](const String&, String& input) {
    String code = inputCode(input);
    if (!code.length()) return false;
    if (!curPower) sendCmd("PWR01");
    sendCmd("SLI" + code);
    return true;
  });
  spk.onMediaControl([](const String&, String& control) {
    control.toUpperCase();
    if (control == "PLAY") sendCmd("NTCPLAY");
    else if (control == "PAUSE") sendCmd("NTCPAUSE");
    else if (control == "STOP") sendCmd("NTCSTOP");
    else if (control == "NEXT") sendCmd("NTCTRUP");
    else if (control == "PREVIOUS") sendCmd("NTCTRDN");
    else return false;
    return true;
  });

  SinricPro.onConnected([] { connected = true; Serial.println("Sinric Pro connected"); });
  SinricPro.onDisconnected([] { connected = false; });
  SinricPro.restoreDeviceStates(false);
  SinricPro.begin(vc.appKey, vc.appSecret);
}

void voiceHandle() {
  if (enabled) SinricPro.handle();
}

bool voiceConnected() { return connected; }

void voiceOnReceiverMessage(const String& msg) {
  if (msg.length() < 5) return;
  String cmd = msg.substring(0, 3), arg = msg.substring(3);
  if (cmd == "PWR") {
    bool on = arg == "01";
    if (on != curPower) {
      curPower = on;
      if (enabled) speaker().sendPowerStateEvent(on);
    }
  } else if (cmd == "MVL" && arg != "N/A") {
    int v = strtol(arg.c_str(), nullptr, 16);
    if (v != curVolume) {
      curVolume = v;
      if (enabled) speaker().sendVolumeEvent(v);
    }
  } else if (cmd == "AMT") {
    if (enabled) speaker().sendMuteEvent(arg == "01");
  }
}
