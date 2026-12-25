import { createServer } from 'node:http'

const server = createServer((req, res) => {
  // /slow は返事をしない
  if (req.url === '/slow') return
  const status = req.url === '/' ? 200 : req.url === '/error' ? 500 : 404
  res.writeHead(status, { 'Content-Type': 'text/plain' })
  res.end(status === 200 ? 'hello\n' : `${status}\n`)
})

server.listen(3100, '127.0.0.1', () => {
  console.log('listening on http://127.0.0.1:3100')
})
