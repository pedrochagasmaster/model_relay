#!/usr/bin/env node
import http from "node:http"
import { URL } from "node:url"

const listenPort = Number(process.env.OPENCODE_PROXY_PORT || "4097")
const target = new URL(process.env.OPENCODE_RELAY_URL || "http://127.0.0.1:4096")

function rewritePath(path) {
  if (path.startsWith("/api/config/providers")) {
    return path.replace("/api/config/providers", "/config/providers")
  }
  if (path.startsWith("/api/models")) {
    return path.replace("/api/models", "/provider")
  }
  return path
}

const server = http.createServer((req, res) => {
  const targetPath = rewritePath(req.url || "/")
  const options = {
    hostname: target.hostname,
    port: target.port || 80,
    method: req.method,
    path: targetPath,
    headers: {
      ...req.headers,
      host: target.host,
    },
  }

  const proxyReq = http.request(options, (proxyRes) => {
    res.writeHead(proxyRes.statusCode || 502, proxyRes.headers)
    proxyRes.pipe(res)
  })

  proxyReq.on("error", (error) => {
    res.writeHead(502, { "content-type": "application/json" })
    res.end(JSON.stringify({ error: error.message }))
  })

  req.pipe(proxyReq)
})

server.listen(listenPort, "127.0.0.1", () => {
  console.error(`opencode api proxy listening on http://127.0.0.1:${listenPort}`)
  console.error(`forwarding to ${target.href}`)
})
