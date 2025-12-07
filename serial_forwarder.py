#!/usr/bin/env python3
# serial_forwarder.py
# Reads ASCII lines from a serial port and POSTs JSON to a server endpoint.
# Usage: edit PORT, BAUD, SERVER_URL below or set env vars SF_PORT, SF_BAUD, SF_URL.

import time, sys, os, json, re
import requests
import serial
from serial.serialutil import SerialException

# --- CONFIG (EDIT THESE) ---
PORT = os.environ.get("SF_PORT", "COM8")         # FPGA COM port (example COM8)
BAUD = int(os.environ.get("SF_BAUD", "115200"))  # baud rate
SERVER_URL = os.environ.get("SF_URL", "http://10.104.202.192:5000/found")
READ_TIMEOUT = 1.0    # seconds for serial.read timeout
POST_TIMEOUT = 5.0    # seconds for HTTP requests
RECONNECT_DELAY = 2.0 # seconds before retrying serial open
# ---------------------------

# Regexes for parsing
HEX_RE = re.compile(r'^[0-9A-Fa-f]{32,64}$')
ALNUM_RE = re.compile(r'^[A-Za-z0-9_-]+$')

def parse_found_line(line: str):
    """
    Accepts either:
      - "FOUND <nonce> <hash>"
      - "<id> <hexhash>"  (id alnum, hash 32..64 hex chars)
    Returns (nonce, hash) or None if not recognized.
    """
    s = line.strip()
    if not s:
        return None

    # case 1: explicit FOUND keyword
    if s.startswith("FOUND "):
        parts = s.split()
        if len(parts) >= 3 and HEX_RE.match(parts[2]):
            return parts[1].strip(), parts[2].strip()
        if len(parts) >= 3:
            return parts[1].strip(), parts[2].strip()
        return None

    # case 2: two-token generic "ID HASH"
    parts = s.split()
    if len(parts) >= 2:
        idtok = parts[0].strip()
        hashtok = parts[1].strip()
        # accept if id is alnum-like and hash looks hex-ish and length 32..64
        if ALNUM_RE.match(idtok) and HEX_RE.match(hashtok):
            return idtok, hashtok
        # fallback: if first token length looks like nonce (<=16) and second token hex-ish
        if len(idtok) <= 16 and all(c.isalnum() for c in idtok) and len(hashtok) >= 16:
            return idtok, hashtok

    return None

def forward_json(nonce, hashv):
    payload = {"nonce": nonce, "hash": hashv}
    try:
        r = requests.post(SERVER_URL, json=payload, timeout=POST_TIMEOUT)
        return r.status_code, r.text
    except Exception as e:
        return None, str(e)

def run():
    print(f"[serial-forwarder] PORT={PORT} BAUD={BAUD} -> {SERVER_URL}")
    ser = None
    while True:
        if ser is None:
            try:
                ser = serial.Serial(PORT, BAUD, timeout=READ_TIMEOUT)
                print(f"[serial-forwarder] Opened serial {PORT} @ {BAUD}")
            except SerialException as e:
                print(f"[serial-forwarder] Cannot open {PORT}: {e}. Retrying in {RECONNECT_DELAY}s")
                time.sleep(RECONNECT_DELAY)
                continue

        try:
            line = ser.readline().decode(errors="replace")
            if not line:
                continue
            ts = time.strftime("%Y-%m-%d %H:%M:%S")
            print(f"[{ts}] RAW: {line.strip()}")
            parsed = parse_found_line(line)
            if parsed:
                nonce, hashv = parsed
                print(f"[{ts}] Parsed nonce={nonce} hash[0..15]={hashv[:16]}...")
                code, resp = forward_json(nonce, hashv)
                if code is None:
                    print(f"[{ts}] POST ERROR: {resp}")
                else:
                    print(f"[{ts}] POST -> {code} resp={resp}")
            else:
                # not a FOUND-like line; ignore or log (already printed raw)
                pass

        except SerialException as e:
            print(f"[serial-forwarder] Serial exception: {e}. Closing and retrying.")
            try:
                ser.close()
            except:
                pass
            ser = None
            time.sleep(RECONNECT_DELAY)
        except KeyboardInterrupt:
            print("Interrupted by user -- exiting")
            try:
                if ser and ser.is_open: ser.close()
            except: pass
            sys.exit(0)
        except Exception as e:
            print(f"[serial-forwarder] Unexpected error: {e}")
            time.sleep(1.0)

if __name__ == "__main__":
    run()
