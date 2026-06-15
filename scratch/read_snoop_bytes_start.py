import struct

def parse_btsnoop(file_path):
    with open(file_path, 'rb') as f:
        header = f.read(16)
        if len(header) < 16:
            return
        
        name, version, datalink = struct.unpack('>8sII', header)
        
        packet_count = 0
        while True:
            pkt_header = f.read(24)
            if len(pkt_header) < 24:
                break
            
            orig_len, incl_len, flags, drops, timestamp = struct.unpack('>IIIIq', pkt_header)
            packet_data = f.read(incl_len)
            
            direction = "RX" if (flags & 1) else "TX"
            yield {
                'num': packet_count + 1,
                'direction': direction,
                'timestamp': timestamp,
                'data': packet_data
            }
            packet_count += 1

pkts = list(parse_btsnoop(r"c:\Users\usama\Desktop\hci\lepod\FS\data\misc\bluetooth\logs\btsnoop_hci.log"))

print("Listing first 20 responses (from start of file):")
count = 0
for p in pkts:
    data = p['data']
    if len(data) < 13 or data[0] != 0x02:
        continue
    
    cid = struct.unpack('<H', data[7:9])[0]
    if cid == 4:  # ATT
        opcode = data[9]
        handle = struct.unpack('<H', data[10:12])[0]
        if opcode == 0x1b and handle == 0x0027:  # Notification
            proto_pkt = data[12:]
            if len(proto_pkt) >= 8 and proto_pkt[0] == 0xa5:
                cmd = proto_pkt[1]
                if cmd == 0x03:
                    length = struct.unpack('<H', proto_pkt[5:7])[0]
                    payload_data = proto_pkt[7:7+length]
                    if len(payload_data) >= 25:
                        count += 1
                        if count <= 20:
                            print(f"Pkt #{count} (seq 0x{proto_pkt[4]:02x}): payload[12]={payload_data[12]}, payload[13]={payload_data[13]}, payload[20]={payload_data[20]}, payload[24]={payload_data[24]}, len={len(payload_data)}")
