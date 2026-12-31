package com.hitthedecksports.manager.printing;

import android.Manifest;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothSocket;
import android.content.pm.PackageManager;
import android.content.Context;
import android.os.Build;

import java.io.IOException;
import java.io.OutputStream;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.TimeUnit;

/** One explicit job at a time. Runs on an app-owned background worker, never on the UI thread. */
public final class Cplm10BluetoothTransport {
    private static final UUID SERIAL_PORT = UUID.fromString("00001101-0000-1000-8000-00805f9b34fb");
    private final Context context;
    private final ScheduledExecutorService watchdog = Executors.newSingleThreadScheduledExecutor();

    public Cplm10BluetoothTransport(Context context) {
        this.context = context.getApplicationContext();
    }

    public static final class PrintFailure extends IOException {
        public final boolean labelMayHavePrinted;
        PrintFailure(String message, Throwable cause, boolean labelMayHavePrinted) {
            super(message, cause);
            this.labelMayHavePrinted = labelMayHavePrinted;
        }
    }

    /** This blocking call is deliberately single-label and never retries a job automatically. */
    public synchronized void print(BluetoothDevice device, byte[] landscapePixels) throws PrintFailure {
        boolean sent = false;
        BluetoothSocket socket = null;
        try {
            byte[] job = Cplm10PrintProfile.encodeLabel(landscapePixels);
            if (Build.VERSION.SDK_INT >= 31 &&
                    context.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT)
                            != PackageManager.PERMISSION_GRANTED) {
                throw new IOException("Bluetooth permission is required.");
            }
            if (device == null || device.getBondState() != BluetoothDevice.BOND_BONDED) {
                throw new IOException("Select a paired CPLM10 printer.");
            }
            socket = device.createRfcommSocketToServiceRecord(SERIAL_PORT);
            final BluetoothSocket connection = socket;
            withDeadline(connection, 15, connection::connect);
            OutputStream output = connection.getOutputStream();
            withDeadline(connection, 7, () -> {
                send(output, Cplm10PrintProfile.query(Cplm10PrintProfile.VERSION));
                Cplm10PrintProfile.receive(connection.getInputStream(), Cplm10PrintProfile.VERSION);
            });
            withDeadline(connection, 7, () -> {
                send(output, Cplm10PrintProfile.query(Cplm10PrintProfile.STATUS));
                Cplm10PrintProfile.requireReady(Cplm10PrintProfile.receive(
                        connection.getInputStream(), Cplm10PrintProfile.STATUS));
            });
            // Even a partial write could print a label. Never report this as safely retryable.
            sent = true;
            withDeadline(connection, 15, () -> send(output, job));
            withDeadline(connection, 14, () -> Cplm10PrintProfile.requireReady(
                    Cplm10PrintProfile.receive(connection.getInputStream(), Cplm10PrintProfile.STATUS)));
        } catch (IOException | RuntimeException failure) {
            throw new PrintFailure(sent
                    ? "Print not confirmed. Inspect the label before reprinting."
                    : "No print job sent: " + failure.getMessage(), failure, sent);
        } finally {
            closeSocket(socket);
        }
    }

    private interface Operation {
        void run() throws IOException;
    }

    private void withDeadline(BluetoothSocket socket, int seconds, Operation operation)
            throws IOException {
        ScheduledFuture<?> timeout = watchdog.schedule(() -> closeSocket(socket), seconds, TimeUnit.SECONDS);
        try {
            operation.run();
        } finally {
            timeout.cancel(false);
        }
    }

    private static void send(OutputStream output, byte[] bytes) throws IOException {
        output.write(bytes);
        output.flush();
    }

    private static void closeSocket(BluetoothSocket socket) {
        if (socket != null) {
            try { socket.close(); } catch (IOException ignored) { }
        }
    }

    /** Release when the owning app service is permanently disposed. */
    public synchronized void close() {
        watchdog.shutdownNow();
    }
}
