#pragma once
// Alexa + Google Assistant through Sinric Pro (https://sinric.pro).
#include <Arduino.h>
#include <functional>

struct VoiceConfig {
  String appKey, appSecret, deviceId;
  String spotifyInput;  // SLI code used for "switch to Spotify"
  int volumeCap = 60;   // Highest volume a voice command may set (0-100)
};

using SendFn = std::function<void(const String&)>;

void voiceBegin(const VoiceConfig& cfg, SendFn send);
void voiceHandle();
bool voiceConnected();
// Feed every message from the receiver so voice apps show the real state.
void voiceOnReceiverMessage(const String& msg);
