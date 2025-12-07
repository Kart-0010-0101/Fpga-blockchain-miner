# FPGA Blockchain Miner

A hardware-accelerated cryptocurrency mining demonstration project implemented on the Tang Nano 9K FPGA board. This project showcases SHA-256 hash computation in hardware with real-time communication to a server via UART and ESP8266.

## 🎯 Project Overview

This project implements a Bitcoin-like mining system that:
- Performs SHA-256 hashing directly in FPGA hardware
- Searches for valid nonces that produce hashes with leading zero bits
- Communicates findings via UART to an ESP8266 module
- Forwards results to a Flask-based monitoring server
- Provides real-time visualization of mining activity

## 🏗️ Architecture

### Hardware Components
- **FPGA Board**: Tang Nano 9K (Gowin GW1NR-9C)
- **Microcontroller**: ESP8266 NodeMCU (WiFi connectivity)
- **Interface**: UART communication (115200 baud)

### Software Components
1. **FPGA RTL Design** (SystemVerilog)
   - SHA-256 core implementation
   - Nonce scanner with configurable difficulty
   - UART transmitter
   
2. **ESP8266 Firmware** (Arduino/C++)
   - Serial data receiver
   - WiFi connectivity
   - HTTP client for server communication

3. **Backend Services** (Python)
   - Serial forwarder script
   - Flask web server with real-time dashboard
   - Result logging and statistics

## 📁 Project Structure

```
Miner_demo/
├── src/                          # FPGA RTL source files
│   ├── top.sv                    # Top-level module
│   ├── miner_single.sv           # Mining logic controller
│   ├── sha256_core.sv            # SHA-256 core module
│   ├── sha256_round.sv           # SHA-256 round computation
│   ├── sha256_schedule.sv        # Message schedule generator
│   ├── uart_tx.sv                # UART transmitter
│   ├── miner_uart_print.sv       # UART print formatter
│   ├── top.cst                   # Pin constraints
│   └── top.sdc                   # Timing constraints
├── tb/                           # Testbenches
│   ├── tb_sha256.sv              # SHA-256 core testbench
│   └── tb_miner_single.sv        # Miner testbench
├── Uart_nodeMCU_miner.cpp/       # ESP8266 firmware
│   └── Uart_nodeMCU_miner.cpp.ino
├── serial_forwarder.py           # Serial-to-HTTP bridge
├── server.py                     # Flask monitoring server
├── impl/                         # FPGA implementation files
│   ├── gwsynthesis/              # Synthesis reports
│   └── pnr/                      # Place & route results
└── work/                         # ModelSim/QuestaSim work library
```

## 🚀 Getting Started

### Prerequisites

#### FPGA Development
- Gowin EDA (IDE for Tang Nano 9K)
- ModelSim/QuestaSim (for simulation)
- USB-JTAG drivers for Tang Nano 9K

#### ESP8266 Development
- Arduino IDE with ESP8266 board support
- USB-to-serial drivers

#### Python Environment
- Python 3.7+
- Required packages:
  ```bash
  pip install pyserial requests flask
  ```

### Hardware Setup

1. **FPGA Connections**
   - Connect Tang Nano 9K to PC via USB (programming & power)
   - Connect UART TX pin to ESP8266 RX (via level shifter if needed)
   - Connect ground between FPGA and ESP8266

2. **ESP8266 Connections**
   - Connect to WiFi network
   - Ensure network connectivity to server

### Software Setup

#### 1. FPGA Configuration

1. Open the project in Gowin EDA:
   ```
   File → Open → Miner_demo.gprj
   ```

2. Configure parameters in `src/top.sv`:
   ```systemverilog
   parameter ZERO_BITS = 8;  // Difficulty (leading zero bits)
   ```

3. Synthesize and program the FPGA:
   ```
   Process → Run All (or press F5)
   ```

#### 2. ESP8266 Setup

1. Open `Uart_nodeMCU_miner.cpp/Uart_nodeMCU_miner.cpp.ino` in Arduino IDE

2. Configure WiFi credentials:
   ```cpp
   const char* ssid = "YOUR_WIFI_SSID";
   const char* password = "YOUR_WIFI_PASSWORD";
   const char* serverUrl = "http://SERVER_IP:5000/found";
   ```

3. Upload to ESP8266:
   ```
   Sketch → Upload
   ```

#### 3. Server Setup

1. Start the Flask server:
   ```bash
   python server.py
   ```
   Server will run on `http://0.0.0.0:5000`

2. Access the web dashboard:
   ```
   http://localhost:5000
   ```

#### 4. Serial Forwarder (Alternative to ESP8266)

For direct PC-to-server communication:

1. Configure serial port in `serial_forwarder.py`:
   ```python
   PORT = "COM8"  # Your FPGA serial port
   SERVER_URL = "http://localhost:5000/found"
   ```

2. Run the forwarder:
   ```bash
   python serial_forwarder.py
   ```

## 🔧 Configuration

### Mining Difficulty

Adjust the `ZERO_BITS` parameter in `src/top.sv`:
- `ZERO_BITS = 8`: Fast testing (~1-2 seconds per find)
- `ZERO_BITS = 16`: Medium difficulty (~several minutes)
- `ZERO_BITS = 20`: High difficulty (hours)

### UART Baud Rate

Default: 115200 bps
- FPGA: `miner_uart_print.sv`
- ESP8266: `Serial.begin(115200)`
- Python: `BAUD = 115200`

### Server Configuration

In `server.py`:
```python
LAST_N = 200        # Keep last N results
WINDOW_S = 10       # Time window for hash rate calculation
```

## 📊 Web Dashboard Features

The Flask server provides:
- Real-time hash discovery feed
- Hash rate calculation (hashes/second)
- Total found solutions counter
- Result history table with timestamps
- Nonce and hash values display

## 🧪 Testing & Simulation

### Running Testbenches

```bash
# Compile and simulate SHA-256 core
vsim -do "do compile_sha256.do"

# Compile and simulate miner
vsim -do "do compile_miner.do"
```

### Expected Output

When a valid nonce is found, the FPGA outputs via UART:
```
FOUND <nonce_hex> <hash_hex>
```

Example:
```
FOUND 00001a3f 00000000a1b2c3d4e5f6...
```

## 📈 Performance

### Tang Nano 9K Results
- **Clock Frequency**: 27 MHz (external oscillator)
- **Hash Rate**: ~270 KH/s (single core)
- **Power Consumption**: ~0.5W
- **Resource Usage**: 
  - LUTs: ~2,500 / 8,640
  - FFs: ~1,200 / 6,480
  - BRAMs: 0 / 26

## 🛠️ Troubleshooting

### FPGA Not Finding Hashes
- Check `ZERO_BITS` setting (lower for testing)
- Verify clock is running (LED heartbeat)
- Check synthesis warnings/errors

### UART Communication Issues
- Verify baud rate matches across all components
- Check TX/RX connections and ground
- Use logic analyzer or scope to verify signals

### ESP8266 Connection Problems
- Verify WiFi credentials
- Check server IP and port
- Monitor serial output for debug messages

### Server Not Receiving Data
- Verify firewall settings
- Check network connectivity
- Ensure server is listening on correct interface

## 📚 Technical Details

### SHA-256 Implementation
- Fully pipelined 64-round computation
- Big-endian byte ordering
- Compliant with FIPS 180-4 standard
- Message padding for single 512-bit block

### Mining Algorithm
- Nonce placed at W3 position in message block
- Constants at W0, W1, W2 positions
- Sequential nonce scanning (W3, W3+1, W3+2...)
- Configurable difficulty via leading zero bits

### UART Protocol
- Format: ASCII hex strings
- Line-ending: `\n` (newline)
- No flow control
- Error handling via retry in ESP8266

## 🤝 Contributing

Contributions are welcome! Areas for improvement:
- Multi-core parallel mining
- Dynamic difficulty adjustment
- Web dashboard enhancements
- Power optimization
- Support for other FPGA boards

## 📄 License

This project is provided for educational and demonstration purposes.

## 🙏 Acknowledgments

- SHA-256 specification: NIST FIPS 180-4
- Tang Nano 9K documentation: Sipeed/Gowin
- Bitcoin mining concepts: Satoshi Nakamoto

## 📧 Contact

For questions, issues, or suggestions, please open an issue on the GitHub repository.

---

**Note**: This is a demonstration project for educational purposes. It is not intended for production cryptocurrency mining, which requires significantly more computational power and optimized implementations.
