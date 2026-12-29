package xyz.ndika.vpn.service

import org.json.JSONArray
import org.json.JSONObject

/**
 * Converts a Flutter VpnProfile + AppSettings + RoutingRules payload into
 * a valid Xray-core JSON configuration with a TUN inbound matching [mtu].
 */
object XrayConfigBuilder {

    data class BuildResult(
        val ok: Boolean,
        val json: String = "",
        val errorCode: String = "",
        val errorMessage: String = ""
    )

    val supportedProtocols = setOf(
        "vless",
        "vmess",
        "trojan",
        "shadowsocks",
        "wireguard",
        "socks5",
        "http"
    )

    fun build(
        profile: Map<String, Any?>,
        settings: Map<String, Any?>,
        routingRules: List<Map<String, Any?>>
    ): BuildResult {
        val protocol = (profile["protocol"] as? String)?.lowercase()?.trim().orEmpty()
        val mtu = ((settings["mtu"] as? Number)?.toInt() ?: 1400).coerceIn(1280, 1500)
        val rawConfig = (profile["rawConfig"] as? String)?.trim().orEmpty()

        // Allow custom full Xray JSON when provided
        if (rawConfig.isNotEmpty() && protocol in supportedProtocols) {
            return runCatching {
                val root = JSONObject(rawConfig)
                ensureStatsAndTun(root, mtu)
                BuildResult(ok = true, json = root.toString())
            }.getOrElse { e ->
                BuildResult(
                    ok = false,
                    errorCode = "INVALID_RAW_JSON",
                    errorMessage = "Raw JSON tidak valid: ${e.message}"
                )
            }
        }

        if (protocol !in supportedProtocols) {
            return BuildResult(
                ok = false,
                errorCode = "PROTOCOL_ENGINE_UNAVAILABLE",
                errorMessage = "Protokol '${protocol.uppercase()}' membutuhkan core terpisah (SSH/OpenVPN/Psiphon/Hysteria2/UDP Custom). Saat ini core aktif adalah Xray-core (VLESS, VMess, Trojan, Shadowsocks, WireGuard, SOCKS5, HTTP)."
            )
        }

        val rawHost = (profile["host"] as? String)?.trim().orEmpty()
        var host = rawHost
        var port = (profile["port"] as? Number)?.toInt() ?: 443
        // Defensively split "host:port" (e.g. "104.18.8.196:443") so Xray never gets "ip:443:443".
        if (host.contains(":") && !host.contains("[") && host.count { it == ':' } == 1) {
            val maybeHost = host.substringBefore(":").trim()
            val maybePort = host.substringAfter(":").trim().toIntOrNull()
            if (maybeHost.isNotEmpty() && maybePort != null && maybePort in 1..65535) {
                host = maybeHost
                if (port <= 0) port = maybePort
            }
        }
        if (host.isEmpty()) {
            return BuildResult(
                ok = false,
                errorCode = "INVALID_HOST",
                errorMessage = "Host / IP server tidak boleh kosong."
            )
        }

        val proxyOutbound = when (protocol) {
            "vless" -> buildVlessOutbound(profile, host, port)
            "vmess" -> buildVmessOutbound(profile, host, port)
            "trojan" -> buildTrojanOutbound(profile, host, port)
            "shadowsocks" -> buildShadowsocksOutbound(profile, host, port)
            "wireguard" -> buildWireGuardOutbound(profile, host, port)
            "socks5" -> buildSocksOutbound(profile, host, port)
            "http" -> buildHttpOutbound(profile, host, port)
            else -> return BuildResult(false, errorCode = "UNSUPPORTED", errorMessage = "Protokol belum didukung.")
        }

        val root = JSONObject().apply {
            put("stats", JSONObject())
            put("log", JSONObject().put("loglevel", "warning"))
            put("policy", buildPolicy())
            put("inbounds", buildInbounds(mtu, settings))
            put("outbounds", JSONArray().apply {
                put(proxyOutbound)
                put(JSONObject().apply {
                    put("tag", "direct")
                    put("protocol", "freedom")
                    put("settings", JSONObject().put("domainStrategy", "UseIP"))
                })
                put(JSONObject().apply {
                    put("tag", "block")
                    put("protocol", "freedom")
                    put("settings", JSONObject().put("firewall", JSONArray().put(
                        JSONObject().put("action", "block")
                    )))
                })
            })
            put("dns", buildDns(settings))
            put("routing", buildRouting(routingRules))
        }

        return BuildResult(ok = true, json = root.toString())
    }

    private fun ensureStatsAndTun(root: JSONObject, mtu: Int) {
        stripRemovedTlsFields(root)
        flattenLegacyOutbounds(root)
        if (!root.has("stats")) root.put("stats", JSONObject())
        if (!root.has("policy")) root.put("policy", buildPolicy())
        val inbounds = root.optJSONArray("inbounds") ?: JSONArray().also { root.put("inbounds", it) }
        var hasTun = false
        for (i in 0 until inbounds.length()) {
            val ib = inbounds.optJSONObject(i) ?: continue
            if (ib.optString("protocol").equals("tun", ignoreCase = true)) {
                hasTun = true
                val st = ib.optJSONObject("settings") ?: JSONObject().also { ib.put("settings", it) }
                if (!st.has("name")) st.put("name", "xray0")
                st.put("MTU", mtu)
            }
        }
        if (!hasTun) {
            inbounds.put(buildTunInbound(mtu))
        }
    }

    /** Xray-core v26+ rejects `allowInsecure` in tlsSettings; strip it recursively. */
    private fun stripRemovedTlsFields(node: Any?) {
        when (node) {
            is JSONObject -> {
                if (node.has("allowInsecure")) {
                    node.remove("allowInsecure")
                }
                val keys = node.keys()
                while (keys.hasNext()) {
                    stripRemovedTlsFields(node.opt(keys.next()))
                }
            }
            is JSONArray -> {
                for (i in 0 until node.length()) {
                    stripRemovedTlsFields(node.opt(i))
                }
            }
        }
    }

    /** Auto-migrates legacy `settings.vnext` / `settings.servers` outbounds to Xray v26 flat `settings`. */
    private fun flattenLegacyOutbounds(root: JSONObject) {
        val outbounds = root.optJSONArray("outbounds") ?: return
        for (i in 0 until outbounds.length()) {
            val ob = outbounds.optJSONObject(i) ?: continue
            val proto = ob.optString("protocol").lowercase()
            val st = ob.optJSONObject("settings") ?: continue
            if ((proto == "vless" || proto == "vmess") && st.has("vnext")) {
                val first = st.optJSONArray("vnext")?.optJSONObject(0) ?: continue
                val flat = JSONObject().apply {
                    put("address", first.optString("address"))
                    put("port", first.optInt("port"))
                    val u = first.optJSONArray("users")?.optJSONObject(0)
                    if (u != null) {
                        val keys = u.keys()
                        while (keys.hasNext()) {
                            val k = keys.next()
                            put(k, u.opt(k))
                        }
                    }
                }
                ob.put("settings", flat)
            } else if ((proto == "trojan" || proto == "shadowsocks" || proto == "socks" || proto == "http") && st.has("servers")) {
                val first = st.optJSONArray("servers")?.optJSONObject(0) ?: continue
                val flat = JSONObject()
                val keys = first.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    if (k == "users") {
                        val u = first.optJSONArray("users")?.optJSONObject(0)
                        if (u != null) {
                            if (u.has("user")) flat.put("user", u.opt("user"))
                            if (u.has("pass")) flat.put("pass", u.opt("pass"))
                        }
                    } else {
                        flat.put(k, first.opt(k))
                    }
                }
                ob.put("settings", flat)
            }
        }
    }

    private fun buildPolicy(): JSONObject = JSONObject().apply {
        put("levels", JSONObject().put("8", JSONObject().apply {
            put("handshake", 4)
            put("connIdle", 300)
            put("uplinkOnly", 1)
            put("downlinkOnly", 1)
        }))
        put("system", JSONObject().apply {
            put("statsOutboundUplink", true)
            put("statsOutboundDownlink", true)
        })
    }

    private fun buildTunInbound(mtu: Int): JSONObject = JSONObject().apply {
        put("tag", "tun")
        put("protocol", "tun")
        put("settings", JSONObject().apply {
            put("name", "xray0")
            put("MTU", mtu)
            put("userLevel", 8)
        })
        put("sniffing", JSONObject().apply {
            put("enabled", true)
            put("destOverride", JSONArray().apply {
                put("http")
                put("tls")
                put("quic")
            })
        })
    }

    private fun buildInbounds(mtu: Int, settings: Map<String, Any?>): JSONArray = JSONArray().apply {
        val shareEnabled = settings["shareNetEnabled"] as? Boolean ?: false
        val shareMode = (settings["shareNetMode"] as? String)?.lowercase() ?: "nonroot"
        val shareLan = shareEnabled && shareMode == "nonroot"
        val listenAddr = if (shareLan) "0.0.0.0" else "127.0.0.1"
        val httpPort = ShareNetManager.resolveHttpPort(
            (settings["shareNetHttpPort"] as? Number)?.toInt() ?: 10809
        )
        val basicAuth = settings["shareNetBasicAuth"] as? Boolean ?: false
        val authUser = (settings["shareNetUser"] as? String)?.trim().orEmpty()
        val authPass = (settings["shareNetPass"] as? String).orEmpty()

        put(buildTunInbound(mtu))
        put(JSONObject().apply {
            put("tag", "socks")
            put("listen", listenAddr)
            put("port", 10808)
            put("protocol", "socks")
            put("settings", JSONObject().apply {
                if (shareLan && basicAuth && (authUser.isNotEmpty() || authPass.isNotEmpty())) {
                    put("auth", "password")
                    put("accounts", JSONArray().put(JSONObject().apply {
                        put("user", authUser)
                        put("pass", authPass)
                    }))
                } else {
                    put("auth", "noauth")
                }
                put("udp", true)
                put("userLevel", 8)
            })
            put("sniffing", JSONObject().apply {
                put("enabled", true)
                put("destOverride", JSONArray().apply {
                    put("http")
                    put("tls")
                    put("quic")
                })
            })
        })
        if (shareLan) {
            put(JSONObject().apply {
                put("tag", "http-share")
                put("listen", "0.0.0.0")
                put("port", httpPort)
                put("protocol", "http")
                put("settings", JSONObject().apply {
                    put("allowTransparent", false)
                    put("userLevel", 8)
                    if (basicAuth && (authUser.isNotEmpty() || authPass.isNotEmpty())) {
                        put("accounts", JSONArray().put(JSONObject().apply {
                            put("user", authUser)
                            put("pass", authPass)
                        }))
                    }
                })
                put("sniffing", JSONObject().apply {
                    put("enabled", true)
                    put("destOverride", JSONArray().apply {
                        put("http")
                        put("tls")
                        put("quic")
                    })
                })
            })
        }
    }

    private fun buildDns(settings: Map<String, Any?>): JSONObject {
        val primary = (settings["dnsPrimaryV4"] as? String)?.trim().orEmpty().ifEmpty { "1.1.1.1" }
        val fallback = (settings["dnsFallbackV4"] as? String)?.trim().orEmpty().ifEmpty { "8.8.8.8" }
        val servers = JSONArray().apply {
            put(primary)
            if (fallback != primary) put(fallback)
        }
        return JSONObject().put("servers", servers)
    }

    private fun buildRouting(rules: List<Map<String, Any?>>): JSONObject {
        val arr = JSONArray()
        for (rule in rules) {
            if (rule["enabled"] as? Boolean == false) continue
            val outTag = (rule["outboundTag"] as? String)?.ifEmpty { "direct" } ?: "direct"
            val rObj = JSONObject().apply {
                put("type", "field")
                put("outboundTag", outTag)
            }
            val domains = (rule["domains"] as? List<*>)?.mapNotNull { it?.toString()?.trim() }?.filter { it.isNotEmpty() }.orEmpty()
            val ips = (rule["ips"] as? List<*>)?.mapNotNull { it?.toString()?.trim() }?.filter { it.isNotEmpty() }.orEmpty()
            val port = (rule["port"] as? String)?.trim().orEmpty()
            val network = (rule["network"] as? String)?.trim().orEmpty()
            if (domains.isEmpty() && ips.isEmpty() && port.isEmpty() && network.isEmpty()) continue
            if (domains.isNotEmpty()) rObj.put("domain", JSONArray(domains))
            if (ips.isNotEmpty()) rObj.put("ip", JSONArray(ips))
            if (port.isNotEmpty()) rObj.put("port", port)
            if (network.isNotEmpty()) rObj.put("network", network)
            arr.put(rObj)
        }
        return JSONObject().apply {
            put("domainStrategy", "AsIs")
            put("rules", arr)
        }
    }

    private fun buildStreamSettings(profile: Map<String, Any?>, host: String): JSONObject {
        val network = (profile["network"] as? String)?.lowercase()?.trim().orEmpty().ifEmpty { "tcp" }
        val security = (profile["security"] as? String)?.lowercase()?.trim().orEmpty().ifEmpty { "none" }
        val hostHeader = (profile["hostHeader"] as? String)?.trim().orEmpty()
        val sni = (profile["sni"] as? String)?.trim().orEmpty().ifEmpty {
            hostHeader.ifEmpty { host }
        }
        val path = (profile["path"] as? String)?.trim().orEmpty()
        val alpn = (profile["alpn"] as? String)?.trim().orEmpty()
        val fp = (profile["fingerprint"] as? String)?.trim().orEmpty().ifEmpty { "chrome" }
        val pinnedCertSha256 = (profile["pinnedPeerCertSha256"] as? String)?.trim().orEmpty()
        val verifyByName = (profile["verifyPeerCertByName"] as? String)?.trim().orEmpty()

        return JSONObject().apply {
            put("network", if (network == "splithttp") "xhttp" else network)
            put("security", security)

            when (network) {
                "ws" -> {
                    val ws = JSONObject()
                    if (path.isNotEmpty()) ws.put("path", path)
                    if (hostHeader.isNotEmpty()) {
                        ws.put("headers", JSONObject().put("Host", hostHeader))
                    } else if (sni.isNotEmpty()) {
                        ws.put("headers", JSONObject().put("Host", sni))
                    }
                    put("wsSettings", ws)
                }
                "grpc" -> {
                    put("grpcSettings", JSONObject().apply {
                        put("serviceName", path.removePrefix("/"))
                        put("multiMode", false)
                    })
                }
                "xhttp", "splithttp" -> {
                    put("xhttpSettings", JSONObject().apply {
                        if (path.isNotEmpty()) put("path", path)
                        if (hostHeader.isNotEmpty()) put("host", hostHeader)
                    })
                }
            }

            if (security == "tls") {
                // Note: Xray-core v26+ removed `allowInsecure` from tlsSettings.
                val tls = JSONObject().apply {
                    put("serverName", sni)
                    put("fingerprint", fp)
                }
                if (alpn.isNotEmpty()) {
                    tls.put("alpn", JSONArray(alpn.split(",").map { it.trim() }.filter { it.isNotEmpty() }))
                }
                if (pinnedCertSha256.isNotEmpty()) {
                    tls.put("pinnedPeerCertSha256", pinnedCertSha256)
                }
                if (verifyByName.isNotEmpty()) {
                    tls.put("verifyPeerCertByName", verifyByName)
                }
                put("tlsSettings", tls)
            } else if (security == "reality") {
                put("realitySettings", JSONObject().apply {
                    put("serverName", sni)
                    put("fingerprint", fp)
                    put("publicKey", (profile["realityPublicKey"] as? String)?.trim().orEmpty())
                    put("shortId", (profile["realityShortId"] as? String)?.trim().orEmpty())
                    val spx = (profile["realitySpiderX"] as? String)?.trim().orEmpty()
                    if (spx.isNotEmpty()) put("spiderX", spx)
                })
            }
        }
    }

    private fun buildMux(profile: Map<String, Any?>): JSONObject {
        val enabled = profile["enableMux"] as? Boolean ?: false
        val concurrency = ((profile["muxConcurrency"] as? Number)?.toInt() ?: 8).coerceIn(1, 128)
        return JSONObject().apply {
            put("enabled", enabled)
            put("concurrency", if (enabled) concurrency else -1)
        }
    }

    private fun buildVlessOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val uuid = (profile["uuid"] as? String)?.trim().orEmpty()
        val flow = (profile["flow"] as? String)?.trim().orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "vless")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                put("id", uuid)
                put("encryption", "none")
                put("level", 8)
                if (flow.isNotEmpty()) put("flow", flow)
            })
            put("streamSettings", buildStreamSettings(profile, host))
            if (flow.isEmpty()) put("mux", buildMux(profile))
        }
    }

    private fun buildVmessOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val uuid = (profile["uuid"] as? String)?.trim().orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "vmess")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                put("id", uuid)
                put("security", "auto")
                put("level", 8)
            })
            put("streamSettings", buildStreamSettings(profile, host))
            put("mux", buildMux(profile))
        }
    }

    private fun buildTrojanOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val password = (profile["password"] as? String).orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "trojan")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                put("password", password)
                put("level", 8)
            })
            put("streamSettings", buildStreamSettings(profile, host))
            put("mux", buildMux(profile))
        }
    }

    private fun buildShadowsocksOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val method = (profile["ssMethod"] as? String)?.trim().orEmpty().ifEmpty { "chacha20-ietf-poly1305" }
        val password = (profile["password"] as? String).orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "shadowsocks")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                put("method", method)
                put("password", password)
                put("level", 8)
            })
            put("streamSettings", JSONObject().put("network", "tcp"))
        }
    }

    private fun buildWireGuardOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val secretKey = (profile["wgSecretKey"] as? String)?.trim().orEmpty()
        val pubKey = (profile["wgPublicKey"] as? String)?.trim().orEmpty()
        val psk = (profile["wgPresharedKey"] as? String)?.trim().orEmpty()
        val addr = (profile["wgAddress"] as? String)?.trim().orEmpty().ifEmpty { "10.0.0.2/32" }
        val mtu = ((profile["wgMtu"] as? Number)?.toInt() ?: 1280).coerceIn(1280, 1500)
        val peer = JSONObject().apply {
            put("endpoint", "$host:$port")
            put("publicKey", pubKey)
            if (psk.isNotEmpty()) put("preSharedKey", psk)
        }
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "wireguard")
            put("settings", JSONObject().apply {
                put("secretKey", secretKey)
                put("address", JSONArray().put(addr))
                put("mtu", mtu)
                put("peers", JSONArray().put(peer))
            })
        }
    }

    private fun buildSocksOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val user = (profile["username"] as? String)?.trim().orEmpty()
        val pass = (profile["password"] as? String).orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "socks")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                if (user.isNotEmpty()) {
                    put("user", user)
                    put("pass", pass)
                }
            })
        }
    }

    private fun buildHttpOutbound(profile: Map<String, Any?>, host: String, port: Int): JSONObject {
        val user = (profile["username"] as? String)?.trim().orEmpty()
        val pass = (profile["password"] as? String).orEmpty()
        return JSONObject().apply {
            put("tag", "proxy")
            put("protocol", "http")
            put("settings", JSONObject().apply {
                put("address", host)
                put("port", port)
                if (user.isNotEmpty()) {
                    put("user", user)
                    put("pass", pass)
                }
            })
        }
    }
}
