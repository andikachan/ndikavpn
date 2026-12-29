package xyz.ndika.vpn.service

import android.net.VpnService
import android.os.ParcelFileDescriptor
import net.openvpn.ovpn3.ClientAPI_Config
import net.openvpn.ovpn3.ClientAPI_Event
import net.openvpn.ovpn3.ClientAPI_LogInfo
import net.openvpn.ovpn3.ClientAPI_OpenVPNClient
import net.openvpn.ovpn3.ClientAPI_ProvideCreds
import net.openvpn.ovpn3.ClientAPI_StringVec
import org.json.JSONObject

/**
 * Real OpenVPN 3 Core runner powered by `io.github.tim06:openvpn:1.1.3` (`libovpn3.so`).
 */
class OpenVpn3Runner(
    private val vpnService: VpnService,
    private val onState: (String, String) -> Unit,
    private val onLog: (String, String) -> Unit
) {
    private var client: InternalClient? = null
    private var tunPfd: ParcelFileDescriptor? = null

    fun start(profileJson: String, sessionName: String, fallbackMtu: Int): Boolean {
        val p = JSONObject(profileJson)
        val rawOvpn = p.optString("rawConfig").trim()
        if (rawOvpn.isEmpty()) {
            onLog("ERROR", "Isi Raw .ovpn Config terlebih dahulu untuk profil OpenVPN.")
            return false
        }
        val user = p.optString("username").trim()
        val pass = p.optString("password")

        val internal = InternalClient(
            vpnService = vpnService,
            sessionName = sessionName,
            fallbackMtu = fallbackMtu,
            onTunEstablished = { pfd -> tunPfd = pfd },
            onState = onState,
            onLog = onLog
        )
        client = internal

        val cfg = ClientAPI_Config().apply {
            content = rawOvpn
        }
        val eval = internal.eval_config(cfg)
        if (eval.error) {
            onLog("ERROR", "Config .ovpn tidak valid: ${eval.message}")
            return false
        }
        if (user.isNotEmpty() || pass.isNotEmpty()) {
            internal.provide_creds(ClientAPI_ProvideCreds().apply {
                username = user
                password = pass
            })
        }

        Thread {
            val st = internal.connect()
            if (st.error) {
                onLog("ERROR", "OpenVPN3 error: ${st.status} ${st.message}")
                onState("failed", st.message ?: "OpenVPN3 gagal terhubung.")
            }
        }.start()
        return true
    }

    fun stats(): Pair<Long, Long> {
        val c = client ?: return 0L to 0L
        return runCatching {
            val ts = c.transport_stats()
            ts.bytesOut to ts.bytesIn
        }.getOrDefault(0L to 0L)
    }

    fun stop() {
        runCatching { client?.stop() }
        client = null
        runCatching { tunPfd?.close() }
        tunPfd = null
    }

    private class InternalClient(
        private val vpnService: VpnService,
        private val sessionName: String,
        private val fallbackMtu: Int,
        private val onTunEstablished: (ParcelFileDescriptor) -> Unit,
        private val onState: (String, String) -> Unit,
        private val onLog: (String, String) -> Unit
    ) : ClientAPI_OpenVPNClient() {

        companion object {
            init {
                System.loadLibrary("ovpn3")
            }
        }

        private var builder: VpnService.Builder = vpnService.Builder()

        override fun socket_protect(socket: Int, remote: String?, ipv6: Boolean): Boolean {
            return vpnService.protect(socket)
        }

        override fun tun_builder_new(): Boolean {
            builder = vpnService.Builder()
                .setSession(sessionName)
                .setMtu(fallbackMtu)
            runCatching { builder.addDisallowedApplication(vpnService.packageName) }
            return true
        }

        override fun tun_builder_set_mtu(mtu: Int): Boolean {
            if (mtu > 0) builder.setMtu(mtu)
            return true
        }

        override fun tun_builder_add_address(
            address: String?,
            prefixLength: Int,
            gateway: String?,
            ipv6: Boolean,
            net30: Boolean
        ): Boolean {
            if (!address.isNullOrBlank()) {
                runCatching { builder.addAddress(address, prefixLength) }
            }
            return true
        }

        override fun tun_builder_add_route(
            address: String?,
            prefixLength: Int,
            metric: Int,
            ipv6: Boolean
        ): Boolean {
            if (!address.isNullOrBlank() && address != "remote_host") {
                runCatching { builder.addRoute(address, prefixLength) }
            }
            return true
        }

        override fun tun_builder_add_dns_server(address: String?, ipv6: Boolean): Boolean {
            if (!address.isNullOrBlank()) {
                runCatching { builder.addDnsServer(address) }
            }
            return true
        }

        override fun tun_builder_reroute_gw(ipv4: Boolean, ipv6: Boolean, flags: Long): Boolean {
            if (ipv4) runCatching { builder.addRoute("0.0.0.0", 0) }
            if (ipv6) runCatching { builder.addRoute("::", 0) }
            return true
        }

        override fun tun_builder_get_local_networks(ipv6: Boolean): ClientAPI_StringVec =
            ClientAPI_StringVec()

        override fun tun_builder_establish(): Int {
            val pfd = builder.establish() ?: return -1
            onTunEstablished(pfd)
            return pfd.detachFd()
        }

        override fun event(ev: ClientAPI_Event?) {
            val name = ev?.name ?: return
            val info = ev.info.orEmpty()
            onLog("OVPN3", "$name $info".trim())
            if (name == "CONNECTED") {
                onState("connected", "Terhubung (OpenVPN 3)")
            } else if (name == "DISCONNECTED") {
                onState("disconnected", "OpenVPN 3 terputus.")
            }
        }

        override fun log(arg0: ClientAPI_LogInfo?) {
            val text = arg0?.text?.trim().orEmpty()
            if (text.isNotEmpty()) onLog("OVPN3", text.take(180))
        }
    }
}
