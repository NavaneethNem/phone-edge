# Vendored Deskflow Bridge sources

These C sources come from [Deskflow Bridge v0.1.12](https://github.com/gh6497/deskflow-bridge/tree/v0.1.12) at commit `d81479f15139dd08d28a3e8fbf76e5085d48486e`. They retain the upstream Apache-2.0 license and notices.

Phone Edge modifies `bridge.c` and `bridge.h` to send gestures as keyboard shortcuts, and `deskflow_client.c` to consume already-decrypted TLS data before polling. The retained `THIRD_PARTY.md` describes the upstream desktop distribution. Phone Edge builds a separate command-line bridge with system libusb, OpenSSL, and libsystemd.
