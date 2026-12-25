import { createServer } from 'node:http'

const server = createServer((_req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/plain' })
  res.end('hello\n')
})

server.listen(3100, '127.0.0.1', () => {
  console.log('listening on http://127.0.0.1:3100')
})
