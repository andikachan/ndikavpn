package xyz.ndika.vpn.service

import com.jcraft.jsch.ChannelDirectTCPIP
import com.jcraft.jsch.Session
import java.io.InputStream
import java.io.OutputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Lightweight local SOCKS5 proxy forwarding TCP CONNECT streams over an active
 * JSch SSH session via `direct-tcpip` channels.
 */
class LocalSocks5Server(
    private val session: Session,
    private val port: Int = 10808
) {
    private var serverSocket: ServerSocket? = null
    private val running = AtomicBoolean(false)
    private val pool: ExecutorService = Executors.newCachedThreadPool()
    val totalRx = AtomicLong(0L)
    val totalTx = AtomicLong(0L)

    fun start() {
        if (!running.compareAndSet(false, true)) return
        val ss = ServerSocket(port, 64, InetAddress.getByName("127.0.0.1"))
        serverSocket = ss
        pool.execute {
            while (running.get() && !ss.isClosed) {
                val client = runCatching { ss.accept() }.getOrNull() ?: break
                pool.execute { handleClient(client) }
            }
        }
    }

    private fun handleClient(client: Socket) {
        var channel: ChannelDirectTCPIP? = null
        try {
            client.tcpNoDelay = true
            val cin = client.getInputStream()
            val cout = client.getOutputStream()

            // SOCKS5 Greeting
            val ver = cin.read()
            if (ver != 0x05) return
            val nMethods = cin.read()
            if (nMethods <= 0) return
            readExact(cin, nMethods)
            cout.write(byteArrayOf(0x05, 0x00)) // NO AUTH
            cout.flush()

            // SOCKS5 Request
            val req = readExact(cin, 4)
            if (req[0].toInt() != 0x05 || req[1].toInt() != 0x01) { // CONNECT only
                cout.write(byteArrayOf(0x05, 0x07, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                cout.flush()
                return
            }

            val atyp = req[3].toInt() and 0xFF
            val destHost: String = when (atyp) {
                0x01 -> {
                    val ip = readExact(cin, 4)
                    ip.joinToString(".") { (it.toInt() and 0xFF).toString() }
                }
                0x03 -> {
                    val len = cin.read()
                    if (len <= 0) return
                    String(readExact(cin, len), Charsets.US_ASCII)
                }
                0x04 -> {
                    val ip = readExact(cin, 16)
                    InetAddress.getByAddress(ip).hostAddress ?: return
                }
                else -> return
            }
            val portBytes = readExact(cin, 2)
            val destPort = ((portBytes[0].toInt() and 0xFF) shl 8) or (portBytes[1].toInt() and 0xFF)

            if (!session.isConnected) {
                cout.write(byteArrayOf(0x05, 0x01, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                cout.flush()
                return
            }

            val ch = session.openChannel("direct-tcpip") as ChannelDirectTCPIP
            channel = ch
            ch.setHost(destHost)
            ch.setPort(destPort)
            val sin = ch.inputStream
            val sout = ch.outputStream
            ch.connect(10000)

            // Reply OK
            cout.write(byteArrayOf(0x05, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
            cout.flush()

            // Bidirectional relay
            val up = pool.submit { relay(cin, sout, totalTx) }
            relay(sin, cout, totalRx)
            up.cancel(true)
        } catch (_: Exception) {
        } finally {
            runCatching { channel?.disconnect() }
            runCatching { client.close() }
        }
    }

    private fun relay(input: InputStream, output: OutputStream, counter: AtomicLong) {
        val buf = ByteArray(16384)
        try {
            while (running.get()) {
                val n = input.read(buf)
                if (n <= 0) break
                output.write(buf, 0, n)
                output.flush()
                counter.addAndGet(n.toLong())
            }
        } catch (_: Exception) {
        }
    }

    private fun readExact(input: InputStream, len: Int): ByteArray {
        val buf = ByteArray(len)
        var off = 0
        while (off < len) {
            val n = input.read(buf, off, len - off)
            if (n < 0) throw java.io.EOFException()
            off += n
        }
        return buf
    }

    fun stop() {
        running.set(false)
        runCatching { serverSocket?.close() }
        serverSocket = null
        pool.shutdownNow()
    }
}
