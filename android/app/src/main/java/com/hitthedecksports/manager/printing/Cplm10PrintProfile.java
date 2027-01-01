package com.hitthedecksports.manager.printing;

import java.io.ByteArrayOutputStream;
import java.io.EOFException;
import java.io.IOException;
import java.io.InputStream;

/** Core Innovation CPLM10, 30 x 15 mm precut stock, verified CP-01 wire format. */
public final class Cplm10PrintProfile {
    public static final int LABEL_WIDTH = 240;
    public static final int LABEL_HEIGHT = 96;
    private static final int BYTES_PER_COLUMN = LABEL_HEIGHT / 8;
    private static final int TRANSPORT_PADDING = 161;
    static final int STATUS = 0xA3;
    static final int VERSION = 0xA8;

    private Cplm10PrintProfile() {}

    /** Input is a landscape bitmap in row-major order: 0 white, 1 black, no grayscale. */
    public static byte[] encodeLabel(byte[] pixels) {
        if (pixels == null || pixels.length != LABEL_WIDTH * LABEL_HEIGHT) {
            throw new IllegalArgumentException("Expected a 240 x 96 monochrome label.");
        }
        byte[][] columns = new byte[LABEL_WIDTH][BYTES_PER_COLUMN];
        for (int y = 0; y < LABEL_HEIGHT; y++) {
            int printerBit = LABEL_HEIGHT - 1 - y;
            for (int x = 0; x < LABEL_WIDTH; x++) {
                byte pixel = pixels[y * LABEL_WIDTH + x];
                if (pixel == 1) {
                    columns[x][printerBit / 8] |= (byte) (1 << (printerBit % 8));
                } else if (pixel != 0) {
                    throw new IllegalArgumentException("Only binary pixels are supported.");
                }
            }
        }
        ByteArrayOutputStream job = new ByteArrayOutputStream();
        // These opcodes and operands are from the verified precut-stock print job.
        command(job, 0xA4, 0x33);
        command(job, 0xAC, 0x64, 0);
        command(job, 0xA6, 0x10, 2);
        command(job, 0xAF, 0xF0, 0x0A);
        command(job, 0xBE, 3);
        command(job, 0xBD, 10);
        for (int column = 0; column < LABEL_WIDTH; column++) {
            if (column == 200) command(job, 0xBD, 10);
            append(job, packet(0xA2, columns[column]));
        }
        command(job, 0xA1, 0xF4, 1, 0x11);
        append(job, query(STATUS));
        append(job, new byte[TRANSPORT_PADDING]);
        return job.toByteArray();
    }

    static byte[] query(int opcode) {
        return packet(opcode, new byte[]{0});
    }

    private static void command(ByteArrayOutputStream target, int opcode, int... operands) {
        byte[] payload = new byte[operands.length];
        for (int i = 0; i < operands.length; i++) payload[i] = (byte) operands[i];
        append(target, packet(opcode, payload));
    }

    private static void append(ByteArrayOutputStream output, byte[] bytes) {
        output.write(bytes, 0, bytes.length);
    }

    private static byte[] packet(int opcode, byte[] payload) {
        ByteArrayOutputStream frame = new ByteArrayOutputStream(payload.length + 8);
        frame.write(0x51);
        frame.write(0x78);
        frame.write(opcode);
        frame.write(0);
        frame.write(payload.length & 0xFF);
        frame.write(payload.length >>> 8);
        append(frame, payload);
        frame.write(checksum(payload));
        frame.write(0xFF);
        return frame.toByteArray();
    }

    static int checksum(byte[] payload) {
        int register = 0;
        for (byte value : payload) {
            register ^= value & 0xFF;
            for (int bit = 0; bit < 8; bit++) {
                boolean high = (register & 0x80) != 0;
                register = (register * 2) & 0xFF;
                if (high) register ^= 0x07;
            }
        }
        return register;
    }

    /** Reads the expected response, rejecting malformed frames instead of guessing success. */
    static byte[] receive(InputStream input, int expectedOpcode) throws IOException {
        boolean prefix = false;
        while (true) {
            int next = read(input);
            if (!prefix || next != 0x78) {
                prefix = next == 0x51;
                continue;
            }
            prefix = false;
            int opcode = read(input);
            int direction = read(input);
            int length = read(input) + 256 * read(input);
            if (length > 256) throw new IOException("Invalid printer response length.");
            byte[] payload = new byte[length];
            for (int i = 0; i < length; i++) payload[i] = (byte) read(input);
            int crc = read(input);
            int terminator = read(input);
            if (crc != checksum(payload) || terminator != 0xFF) {
                throw new IOException("Invalid printer response checksum or terminator.");
            }
            if (direction == 1 && opcode == expectedOpcode) return payload;
        }
    }

    static void requireReady(byte[] payload) throws IOException {
        if (payload.length != 3 || payload[0] != 0) {
            throw new IOException("Printer status differs from the verified ready response.");
        }
    }

    private static int read(InputStream input) throws IOException {
        int value = input.read();
        if (value == -1) throw new EOFException("Printer disconnected.");
        return value;
    }
}
