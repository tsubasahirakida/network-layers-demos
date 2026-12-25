import { createServer } from 'node:http'

const keepAliveTimeout = Number(process.env.DEMO_KEEP_ALIVE_MS ?? 2000)

const server = createServer((_req, res) => {
  const body = 'hello\n'
  res.writeHead(200, {
    'Content-Type': 'text/plain',
    'Content-Length': Buffer.byteLength(body),
  })
  res.end(body)
})

server.keepAliveTimeout = keepAliveTimeout

const log = (message: string) => {
  console.log(`${new Date().toISOString().slice(11, 23)} ${message}`)
}

server.on('connection', (socket) => {
  const port = socket.remotePort
  log(`接続を受けた（相手のポート ${port}）`)
  socket.on('close', () => {
    log(`接続を閉じた（相手のポート ${port}）`)
  })
})

server.on('request', (req) => {
  log(`リクエスト ${req.method} ${req.url}`)
})

server.listen(3100, '127.0.0.1', () => {
  console.log(
    `listening on http://127.0.0.1:3100 (keepAliveTimeout=${server.keepAliveTimeout}, keepAliveTimeoutBuffer=${server.keepAliveTimeoutBuffer})`,
  )
})
