package com.hitthedecksports.manager.printing;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.Arrays;

/** Dependency-free profile regression test. No printer or Android device required. */
public final class Cplm10ProfileTest {
    public static void main(String[] args) throws Exception {
        check(Cplm10PrintProfile.checksum("123456789".getBytes(java.nio.charset.StandardCharsets.US_ASCII)) == 0xF4, "CRC8 check vector");
        byte[] raster = new byte[240 * 96];
        raster[0] = 1;
        raster[95 * 240 + 239] = 1;
        byte[] job = Cplm10PrintProfile.encodeLabel(raster);
        check(job.length == 5047, "wire length");
        int offset = 0;
        int columns = 0;
        int bd = 0;
        int[] prefix = {0xA4, 0xAC, 0xA6, 0xAF, 0xBE, 0xBD};
        byte[][] prefixPayloads = {{0x33}, {0x64,0}, {0x10,2}, {(byte)0xF0,0x0A}, {3}, {10}};
        for (int index = 0; index < 249; index++) {
            check((job[offset] & 255) == 0x51 && (job[offset+1] & 255) == 0x78, "frame marker");
            int opcode = job[offset+2] & 255;
            int count = (job[offset+4] & 255) + 256 * (job[offset+5] & 255);
            byte[] value = Arrays.copyOfRange(job, offset+6, offset+6+count);
            check((job[offset+count+6] & 255) == Cplm10PrintProfile.checksum(value), "frame CRC");
            check((job[offset+count+7] & 255) == 0xFF, "frame terminator");
            if (index < prefix.length) {
                check(opcode == prefix[index], "command order");
                check(Arrays.equals(value, prefixPayloads[index]), "command operands");
            }
            if (opcode == 0xBD) {
                check(columns == (bd == 0 ? 0 : 200), "BD placement");
                check(Arrays.equals(value, new byte[]{10}), "BD operand");
                bd++;
            }
            if (opcode == 0xA2) {
                check(count == 12, "raster column width");
                byte[] expected = new byte[12];
                if (columns == 0) expected[11] = (byte) 0x80;
                if (columns == 239) expected[0] = 1;
                check(Arrays.equals(value, expected), "orientation and bit order");
                columns++;
            }
            if (index == 247) check(opcode == 0xA1 && Arrays.equals(value, new byte[]{(byte)0xF4,1,0x11}), "finish command");
            if (index == 248) check(opcode == 0xA3 && Arrays.equals(value, new byte[]{0}), "status command");
            offset += count + 8;
        }
        check(columns == 240 && bd == 2, "column count");
        check(offset == 4886, "frame length");
        check(Arrays.equals(Arrays.copyOfRange(job, offset, job.length), new byte[161]), "transport padding");
        byte[] reply = {0x51, 0x78, (byte)0xA3, 1, 3, 0, 0, 0, 0, 0, (byte)0xFF};
        Cplm10PrintProfile.requireReady(Cplm10PrintProfile.receive(new ByteArrayInputStream(reply), Cplm10PrintProfile.STATUS));
        reply[9] = 1;
        try {
            Cplm10PrintProfile.receive(new ByteArrayInputStream(reply), Cplm10PrintProfile.STATUS);
            throw new AssertionError("Accepted corrupt response");
        } catch (IOException expected) { }
        try {
            Cplm10PrintProfile.requireReady(new byte[]{1, 0, 0});
            throw new AssertionError("Accepted non-ready response");
        } catch (IOException expected) { }
        raster[15] = 2;
        try {
            Cplm10PrintProfile.encodeLabel(raster);
            throw new AssertionError("Accepted non-binary bitmap");
        } catch (IllegalArgumentException expected) { }
        System.out.println("CPLM10 profile checks passed.");
    }
    private static void check(boolean condition, String description) {
        if (!condition) throw new AssertionError(description);
    }
}
