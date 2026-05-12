#!/usr/bin/env node
import http from "node:http"
import net from "node:net"
import { URL } from "node:url"

const host = process.env.HTTP_PROXY_HOST || "127.0.0.1"
const port = Number(process.env.HTTP_PROXY_PORT || "8888")

const server = http.createServer((req, res) => {
  try {
    const target = new URL(req.url)
    const proxyReq = http.request(
      {
        hostname: target.hostname,
        port: target.port || 80,
        method: req.method,
        path: `${target.pathname}${target.search}`,
        headers: req.headers,
      },
      (proxyRes) => {
        res.writeHead(proxyRes.statusCode || 502, proxyRes.headers)
        proxyRes.pipe(res)
      },
    )
    proxyReq.on("error", (error) => {
      res.writeHead(502, { "content-type": "text/plain" })
      res.end(error.message)
    })
    req.pipe(proxyReq)
  } catch (error) {
    res.writeHead(400, { "content-type": "text/plain" })
    res.end(error.message)
  }
})

server.on("connect", (req, clientSocket, head) => {
  const [hostname, portText] = (req.url || "").split(":")
  const targetPort = Number(portText || "443")
  const serverSocket = net.connect(targetPort, hostname, () => {
    clientSocket.write("HTTP/1.1 200 Connection Established\r\n\r\n")
    if (head.length) serverSocket.write(head)
    serverSocket.pipe(clientSocket)
    clientSocket.pipe(serverSocket)
  })
  const close = () => {
    clientSocket.destroy()
    serverSocket.destroy()
  }
  clientSocket.on("error", close)
  serverSocket.on("error", close)
  clientSocket.on("end", () => serverSocket.end())
  serverSocket.on("end", () => clientSocket.end())
})

server.listen(port, host, () => {
  console.error(`http connect proxy listening on http://${host}:${port}`)
})
