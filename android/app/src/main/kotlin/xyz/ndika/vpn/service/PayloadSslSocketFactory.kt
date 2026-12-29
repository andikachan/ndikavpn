package xyz.ndika.vpn.service

import com.jcraft.jsch.SocketFactory
import java.io.InputStream
import java.io.OutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.security.SecureRandom
import java.security.cert.X509Certificate
import javax.net.ssl.SNIHostName
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLParameters
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

/**
 * Custom JSch SocketFactory supporting:
 * - Direct TCP SSH
 * - Remote HTTP Proxy + Custom Payload injection (`[host]`, `[host_port]`, `[protocol]`,
 *   `[crlf]`, `[cr]`, `[lf]`, `[split]`, `[delay_split]`, `[instant_split]`, `[ua]`)
 * - SSL/TLS wrapping with custom SNI and optional TLS version (1.0 - 1.3)
 */
class PayloadSslSocketFactory(
    private val method: String, // none | http | ssl | enhanced | slowdns
    private val remoteProxy: String,
    private val payload: String,
    private val sni: String,
    private val tlsVersion: String,
    private val allowInsecure: Boolean,
    private val onLog: (String) -> Unit
) : SocketFactory {

    override fun createSocket(host: String, port: Int): Socket {
        val m = method.lowercase()
        val hasProxy = remoteProxy.trim().isNotEmpty() && (m == "http" || m == "enhanced")
        val targetHost: String
        val targetPort: Int

        if (hasProxy) {
            val parts = remoteProxy.trim().split(":")
            targetHost = parts[0].trim()
            targetPort = parts.getOrNull(1)?.toIntOrNull() ?: 8080
        } else {
            targetHost = host
            targetPort = port
        }

        val raw = Socket()
        raw.tcpNoDelay = true
        raw.connect(InetSocketAddress(targetHost, targetPort), 12000)
        raw.soTimeout = 15000

        // Wrap in TLS/SSL when requested
        val socket: Socket = if (m == "ssl") {
            val effectiveSni = sni.trim().ifEmpty { host }
            onLog("SSL/TLS handshake SNI=$effectiveSni...")
            wrapTls(raw, effectiveSni, port)
        } else {
            raw
        }

        // Send HTTP payload when using proxy or explicit custom payload
        if (hasProxy || (payload.trim().isNotEmpty() && m != "slowdns" && m != "none")) {
            val rendered = renderPayload(
                template = payload.trim().ifEmpty {
                    "CONNECT [host_port] [protocol][crlf][crlf]"
                },
                host = host,
                port = port
            )
            onLog("Mengirim payload ke $targetHost:$targetPort...")
            sendWithSplit(socket.getOutputStream(), rendered)
            readHttpHandshakeResponse(socket.getInputStream())
        }

        socket.soTimeout = 0
        return socket
    }

    private fun wrapTls(base: Socket, serverName: String, port: Int): SSLSocket {
        val ctx = SSLContext.getInstance("TLS")
        val trust = if (allowInsecure) {
            arrayOf<TrustManager>(object : X509TrustManager {
                override fun checkClientTrusted(c: Array<out X509Certificate>?, t: String?) {}
                override fun checkServerTrusted(c: Array<out X509Certificate>?, t: String?) {}
                override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
            })
        } else {
            null
        }
        ctx.init(null, trust, SecureRandom())
        val ssl = ctx.socketFactory.createSocket(base, serverName, port, true) as SSLSocket
        val params: SSLParameters = ssl.sslParameters
        if (serverName.isNotEmpty()) {
            runCatching { params.serverNames = listOf(SNIHostName(serverName)) }
        }
        ssl.sslParameters = params
        when (tlsVersion) {
            "1.0" -> ssl.enabledProtocols = arrayOf("TLSv1")
            "1.1" -> ssl.enabledProtocols = arrayOf("TLSv1.1")
            "1.2" -> ssl.enabledProtocols = arrayOf("TLSv1.2")
            "1.3" -> ssl.enabledProtocols = arrayOf("TLSv1.3")
        }
        ssl.startHandshake()
        return ssl
    }

    private fun renderPayload(template: String, host: String, port: Int): String {
        return template
            .replace("[host_port]", "$host:$port")
            .replace("[host]", host)
            .replace("[protocol]", "HTTP/1.1")
            .replace("[ua]", "Mozilla/5.0 (Linux; Android 14) ndikavpn/1.0")
            .replace("[crlf]", "\r\n")
            .replace("[lfcr]", "\n\r")
            .replace("[cr]", "\r")
            .replace("[lf]", "\n")
    }

    private fun sendWithSplit(out: OutputStream, data: String) {
        val markers = Regex("\\[(instant_split|delay_split|split)]")
        var pos = 0
        for (match in markers.findAll(data)) {
            val chunk = data.substring(pos, match.range.first)
            if (chunk.isNotEmpty()) {
                out.write(chunk.toByteArray(Charsets.ISO_8859_1))
                out.flush()
            }
            when (match.groupValues[1]) {
                "delay_split" -> Thread.sleep(1000)
                "split" -> Thread.sleep(150)
                "instant_split" -> Thread.sleep(20)
            }
            pos = match.range.last + 1
        }
        val tail = data.substring(pos)
        if (tail.isNotEmpty()) {
            out.write(tail.toByteArray(Charsets.ISO_8859_1))
            out.flush()
        }
    }

    private fun readHttpHandshakeResponse(input: InputStream) {
        val buf = StringBuilder()
        var b: Int
        while (buf.length < 4096) {
            b = input.read()
            if (b == -1) break
            buf.append(b.toChar())
            if (buf.endsWith("\r\n\r\n") || buf.endsWith("\n\n")) break
        }
        val firstLine = buf.toString().lineSequence().firstOrNull().orEmpty()
        onLog("Respons proxy: ${firstLine.ifEmpty { "(kosong)" }}")
    }

    override fun getInputStream(socket: Socket): InputStream = socket.getInputStream()
    override fun getOutputStream(socket: Socket): OutputStream = socket.getOutputStream()
}
