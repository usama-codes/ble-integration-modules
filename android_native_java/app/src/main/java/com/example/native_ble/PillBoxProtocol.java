package com.example.native_ble;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class PillBoxProtocol {
    public static final int CMD_GET_DEVICE_INFO = 0x03;
    public static final int CMD_DEVICE_INFO_RESPONSE = 0x04;
    public static final int CMD_SYNC_TIME = 0x05;
    public static final int CMD_GET_ALARM_STATUS = 0x0A;
    public static final int CMD_SET_ALARM = 0x30;
    public static final int CMD_SET_ALARM_ACK = 0x31;
    public static final int CMD_ALARM_STATUS_RESPONSE = 0x32;

    public static int calculateChecksum(List<Integer> bytes) {
        int sum = 0;
        for (int b : bytes) {
            sum += b;
        }
        return (0x100 - (sum & 0xFF)) & 0xFF;
    }

    public static boolean verifyChecksum(List<Integer> packet) {
        int sum = 0;
        for (int b : packet) {
            sum += b;
        }
        return (sum & 0xFF) == 0;
    }

    public static List<Integer> buildPacket(int cmdId, List<Integer> data) {
        int payloadLength = 1 + data.size();
        List<Integer> bytesBefore = new ArrayList<>();
        bytesBefore.add(0x07);
        bytesBefore.add(payloadLength);
        bytesBefore.add(cmdId);
        bytesBefore.addAll(data);
        int cs = calculateChecksum(bytesBefore);
        List<Integer> packet = new ArrayList<>(bytesBefore);
        packet.add(cs);
        return packet;
    }

    public static List<Integer> buildGetDeviceInfo() {
        return buildPacket(CMD_GET_DEVICE_INFO, Collections.emptyList());
    }

    public static List<Integer> buildSyncTime() {
        // The device operates in CST (GMT+8) internally, so we MUST send real UTC.
        java.util.Calendar now = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC"));
        long ts = now.getTimeInMillis() / 1000;
        List<Integer> data = new ArrayList<>();
        data.add((int) ((ts >> 24) & 0xFF));
        data.add((int) ((ts >> 16) & 0xFF));
        data.add((int) ((ts >> 8) & 0xFF));
        data.add((int) (ts & 0xFF));
        return buildPacket(CMD_SYNC_TIME, data);
    }

    public static List<Integer> buildGetAlarmStatus() {
        return buildPacket(CMD_GET_ALARM_STATUS, Collections.emptyList());
    }

    public static List<Integer> buildSetAlarm(int slot, boolean enabled, int repeatMode, int timeSecondsSinceMidnightCst, int ringPattern) {
        List<Integer> data = new ArrayList<>();
        data.add(slot);
        data.add(enabled ? 0x01 : 0x00);
        data.add(repeatMode);
        data.add((timeSecondsSinceMidnightCst >> 16) & 0xFF);
        data.add((timeSecondsSinceMidnightCst >> 8) & 0xFF);
        data.add(timeSecondsSinceMidnightCst & 0xFF);
        data.add(ringPattern);
        return buildPacket(CMD_SET_ALARM, data);
    }
}
