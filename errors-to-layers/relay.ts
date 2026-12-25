// 中継（ロードバランサーの役）。127.0.0.1:3101 で待つ。本文のない GET だけを扱う
import { createServer, request } from 'node:http'

// パスの先頭で、後ろを選ぶ。ここにない名前は、送り先が1つもない状態
const backends: Record<string, { host: string; port: number }> = {
  app: { host: '127.0.0.1', port: 3100 },
  down: { host: '127.0.0.1', port: 3999 },
  blackhole: { host: '192.0.2.1', port: 80 },
}

const server = createServer((req, res) => {
  const [, name = '', ...rest] = (req.url ?? '/').split('/')
  const reply = (status: number) => {
    res.writeHead(status, { 'Content-Type': 'text/plain', Server: 'demo-relay' })
    res.end(`relay: ${status}\n`)
  }

  const backend = backends[name]
  if (!backend) return reply(503)

  // 接続と応答を合わせて、3秒まで待つ
  const signal = AbortSignal.timeout(3000)
  const upstream = request({ ...backend, path: `/${rest.join('/')}`, signal }, (back) => {
    res.writeHead(back.statusCode ?? 502, back.headers)
    back.pipe(res)
  })
  upstream.on('error', (error: NodeJS.ErrnoException) => {
    const status = signal.aborted ? 504 : 502
    console.log(`${req.url} -> ${status}（${error.code}）`)
    reply(status)
  })
  upstream.end()
})

server.listen(3101, '127.0.0.1', () => {
  console.log('relay: http://127.0.0.1:3101')
})
