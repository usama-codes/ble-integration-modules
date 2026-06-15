class LepodDecompressor:
    def __init__(self, channel_count):
        self.channel_count = channel_count
        self.state = 0
        self.channel_index = 0
        self.bitmask = 0
        self.last_values = [0] * channel_count
        self.current_values = [0] * channel_count

    def decode_byte(self, b):
        # Convert byte to signed 8-bit
        signed_byte = b
        if signed_byte > 127:
            signed_byte -= 256

        if self.state == 0:
            if self.channel_count == 1:
                if signed_byte == -128:
                    self.state = 1
                    return None
                elif signed_byte == 127:
                    self.state = 3
                    return None
                elif signed_byte == -127:
                    self.state = 4
                    return None
                else:
                    self.last_values[0] += signed_byte
                    self.current_values[0] = self.last_values[0]
                    return list(self.current_values)
            else:
                if signed_byte == -128:
                    self.state = 17
                    self.bitmask = 0
                    self.channel_index = 0
                    return None
                else:
                    self.last_values[self.channel_index] += signed_byte
                    self.current_values[self.channel_index] = self.last_values[self.channel_index]
                    self.channel_index += 1
                    if self.channel_index >= self.channel_count:
                        self.channel_index = 0
                        return list(self.current_values)
                    return None

        elif self.state == 17:
            self.bitmask = signed_byte
            if signed_byte != -1 and signed_byte != 0:
                self.current_values[0] = 0
            self.state = 18
            return None

        elif self.state == 18:
            if (self.bitmask & (1 << self.channel_index)) != 0:
                self.last_values[self.channel_index] = b & 0xFF
                self.state = 19
                return None
            else:
                self.last_values[self.channel_index] += signed_byte
                self.current_values[self.channel_index] = self.last_values[self.channel_index]
                self.channel_index += 1
                if self.channel_index >= self.channel_count:
                    self.state = 0
                    self.channel_index = 0
                    return list(self.current_values)
                return None

        elif self.state == 19:
            high = signed_byte
            low = self.last_values[self.channel_index]
            val = low | (high << 8)
            if val >= 32768:
                val -= 65536
            self.last_values[self.channel_index] = val
            self.current_values[self.channel_index] = val
            self.state = 18
            self.channel_index += 1
            if self.channel_index >= self.channel_count:
                self.state = 0
                self.channel_index = 0
                return list(self.current_values)
            return None

        return None

# Parse the RX packet from user logs
raw_hex = (
    "A5 03 FC 01 BF 3C 02 03 EA 07 06 0B 10 02 02 AB 04 00 00 00 33 00 00 00 00 00 00 01 00 00 00 A7 00 00 00 00 FF 00 00 FF 00 00 00 00 FF FF 00 00 00 00 00 "
    "B2 8E 04 00 40 00 80 FF 0C 00 05 00 06 00 DF FE 2A FE 79 FE 6E FF E9 FF BC D1 C1 2C 34 1A C6 BB DD E5 E2 4B 71 55 FE E5 F6 F8 FA "
    "47 74 57 1D FE 04 05 07 2C 51 38 21 08 0B 0A 0A 14 2C 19 18 0B 12 0B 0A 0C 1A 11 14 13 16 0A 0A 0F 16 15 16 17 0F 07 09 0C 10 "
    "15 12 13 01 05 06 03 02 0D 0A 05 F9 05 03 F9 FB 05 01 FA FE 04 03 FC FE 07 04 FD 08 05 06 04 09 10 0C 07 0F 06 0A 0C 14 17 15 "
    "10 0E 08 0C 0C 13 19 13 10 03 08 09 05 0A 10 0F 09 FE 07 07 FD 00 07"
)

bytes_data = [int(x, 16) for x in raw_hex.split()]
# Payload is packet[7:-1]
payload = bytes_data[7:-1]
print("Payload length:", len(payload))
leadType = payload[21]
print("leadType:", leadType)
channelCount = 8 if leadType == 0 else 4
print("channelCount:", channelCount)

decompressor = LepodDecompressor(channelCount)
waveBytes = payload[40:]
print("WaveBytes length:", len(waveBytes))

frames = []
for b in waveBytes:
    f = decompressor.decode_byte(b)
    if f is not None:
        frames.append(f)

print("Decoded frames count:", len(frames))
if len(frames) > 0:
    print("First 5 frames:")
    for f in frames[:5]:
        print(f)
    print("Last frame:")
    print(frames[-1])
