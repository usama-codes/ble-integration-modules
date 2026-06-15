package com.example.native_ble;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class LepodDecompressor {
    public final int channelCount;
    public int state = 0;
    public int channelIndex = 0;
    public int bitmask = 0;
    public List<Integer> lastValues;
    public List<Integer> currentValues;

    public LepodDecompressor(int channelCount) {
        this.channelCount = channelCount;
        this.lastValues = new ArrayList<>(Collections.nCopies(channelCount, 0));
        this.currentValues = new ArrayList<>(Collections.nCopies(channelCount, 0));
    }

    public List<Integer> decodeByte(int b) {
        int signedByte = b;
        if (signedByte > 127) signedByte -= 256;

        switch (state) {
            case 0:
                if (channelCount == 1) {
                    if (signedByte == -128) {
                        state = 1;
                        return null;
                    } else if (signedByte == 127) {
                        state = 3;
                        return null;
                    } else if (signedByte == -127) {
                        state = 4;
                        return null;
                    } else {
                        lastValues.set(0, lastValues.get(0) + signedByte);
                        currentValues.set(0, lastValues.get(0));
                        return new ArrayList<>(currentValues);
                    }
                } else {
                    if (signedByte == -128) {
                        state = 17;
                        bitmask = 0;
                        channelIndex = 0;
                        return null;
                    } else {
                        lastValues.set(channelIndex, lastValues.get(channelIndex) + signedByte);
                        currentValues.set(channelIndex, lastValues.get(channelIndex));
                        channelIndex++;
                        if (channelIndex >= channelCount) {
                            channelIndex = 0;
                            return new ArrayList<>(currentValues);
                        }
                        return null;
                    }
                }

            case 17:
                bitmask = signedByte;
                if (signedByte != -1 && signedByte != 0) {
                    currentValues.set(0, 0);
                }
                state = 18;
                return null;

            case 18:
                if ((bitmask & (1 << channelIndex)) != 0) {
                    lastValues.set(channelIndex, b & 0xFF);
                    state = 19;
                    return null;
                } else {
                    lastValues.set(channelIndex, lastValues.get(channelIndex) + signedByte);
                    currentValues.set(channelIndex, lastValues.get(channelIndex));
                    channelIndex++;
                    if (channelIndex >= channelCount) {
                        state = 0;
                        channelIndex = 0;
                        return new ArrayList<>(currentValues);
                    }
                    return null;
                }

            case 19:
                int high = signedByte;
                int low = lastValues.get(channelIndex);
                int val = low | (high << 8);
                if (val >= 32768) val -= 65536;

                lastValues.set(channelIndex, val);
                currentValues.set(channelIndex, val);

                state = 18;
                channelIndex++;
                if (channelIndex >= channelCount) {
                    state = 0;
                    channelIndex = 0;
                    return new ArrayList<>(currentValues);
                }
                return null;

            case 1:
                lastValues.set(0, b & 0xFF);
                state = 2;
                return null;
            case 2:
                int val2 = lastValues.get(0) | (signedByte << 8);
                if (val2 >= 32768) val2 -= 65536;
                lastValues.set(0, val2);
                currentValues.set(0, val2);
                state = 0;
                return new ArrayList<>(currentValues);
            case 3:
                lastValues.set(0, lastValues.get(0) + 127 + (b & 0xFF));
                currentValues.set(0, lastValues.get(0));
                state = 0;
                return new ArrayList<>(currentValues);
            case 4:
                lastValues.set(0, lastValues.get(0) + -127 - (b & 0xFF));
                currentValues.set(0, lastValues.get(0));
                state = 0;
                return new ArrayList<>(currentValues);
        }
        return null;
    }
}
