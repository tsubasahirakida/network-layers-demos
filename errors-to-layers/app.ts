// 後ろ（アプリの役）。127.0.0.1:3100 で待つ
import { createServer } from 'node:http'

const server = createServer((req, res) => {
  // /slow は返事をしない
  if (req.url === '/slow') return
  // /close は何も返さずに接続を閉じる
  if (req.url === '/close') {
    req.socket.destroy()
    return
  }
  const status = req.url === '/' ? 200 : req.url === '/error' ? 500 : 404
  res.writeHead(status, { 'Content-Type': 'text/plain', Server: 'demo-app' })
  res.end(`app: ${status}\n`)
})

server.listen(3100, '127.0.0.1', () => {
  console.log('app: http://127.0.0.1:3100')
})
