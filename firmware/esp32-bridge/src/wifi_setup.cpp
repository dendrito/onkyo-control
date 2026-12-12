#include "wifi_setup.h"

#include <WiFi.h>
#include <WiFiManager.h>

bool connectWifi(const char* apName) {
  WiFiManager wm;
  wm.setConfigPortalTimeout(300);
  // First boot (or saved Wi-Fi gone): open an access point with a captive
  // portal to pick the home network.
  return wm.autoConnect(apName);
}
