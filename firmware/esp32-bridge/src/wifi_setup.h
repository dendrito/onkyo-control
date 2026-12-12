#pragma once
// Kept in its own file: WiFiManager pulls in the synchronous WebServer, whose
// HTTP_GET/HTTP_POST names clash with ESPAsyncWebServer's.
bool connectWifi(const char* apName);
