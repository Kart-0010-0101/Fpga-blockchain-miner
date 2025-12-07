// esp_forwarder_debug.ino  — more logging
#include <ESP8266WiFi.h>
#include <ESP8266HTTPClient.h>

const char* ssid = "NAME NOT FOUND";
const char* password = "jpvg1809";
const char* serverUrl = "http://10.104.202.192:5000/found";

WiFiClient client;
HTTPClient http;

void setup() {
  Serial.begin(115200);
  delay(50);
  Serial.println("\n--- esp_forwarder_debug starting ---");
  Serial.printf("serverUrl: %s\n", serverUrl);
  Serial.printf("Attempt WiFi connect: %s\n", ssid);

  WiFi.mode(WIFI_STA);
  WiFi.begin(ssid, password);
  unsigned long t0 = millis();
  while (WiFi.status() != WL_CONNECTED && millis()-t0 < 15000) {
    delay(250);
    Serial.print(".");
  }
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println();
    Serial.printf("WiFi connected, IP: %s\n", WiFi.localIP().toString().c_str());
  } else {
    Serial.println("\nWiFi not connected (timeout). Will still read serial.");
  }
}

String readLineNonBlocking(unsigned long timeout_ms = 3000) {
  String s;
  unsigned long t0 = millis();
  while (millis() - t0 < timeout_ms) {
    while (Serial.available()) {
      char c = (char)Serial.read();
      if (c == '\n') return s;
      if (c != '\r') s += c;
    }
    delay(1);
  }
  return s;
}

bool postFound(const String &nonce_hex, const String &hash_hex) {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("No WiFi - skipping POST");
    return false;
  }
  http.begin(client, serverUrl);
  http.addHeader("Content-Type", "application/json");
  String body = "{\"nonce\":\"" + nonce_hex + "\",\"hash\":\"" + hash_hex + "\"}";
  Serial.println("POST body: " + body);
  int code = http.POST(body);
  String resp = http.getString();
  Serial.printf("HTTP POST -> %d\n", code);
  if (resp.length()) Serial.println("HTTP resp body: " + resp);
  http.end();
  return (code >= 200 && code < 300);
}

void loop() {
  String line = readLineNonBlocking(3000);
  if (line.length() == 0) { delay(10); return; }

  Serial.println("RX_LINE: " + line);

  if (line.startsWith("FOUND ")) {
    int firstSpace = line.indexOf(' ', 6);
    if (firstSpace > 0) {
      String nonce = line.substring(6, firstSpace);
      String hash  = line.substring(firstSpace + 1);
      nonce.trim(); hash.trim();

      Serial.printf("Parsed nonce=%s hash[0..15]=%s...\n", nonce.c_str(), hash.substring(0,16).c_str());
      bool ok = postFound(nonce, hash);
      if (ok) {
        Serial.println("POST OK -> sending ACK to FPGA");
        Serial.print("ACK\n");
      } else {
        Serial.println("POST FAIL");
      }
    } else {
      Serial.println("Malformed FOUND line (no second space)");
    }
  }
  delay(10);
}
