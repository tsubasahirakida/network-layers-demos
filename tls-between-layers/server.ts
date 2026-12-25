import { readFileSync } from 'node:fs'
import { createServer } from 'node:https'

const options = {
  key: readFileSync(new URL('./key.pem', import.meta.url)),
  cert: readFileSync(new URL('./cert.pem', import.meta.url)),
}

const server = createServer(options, (_req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/plain' })
  res.end('hello\n')
})

server.listen(3443, '127.0.0.1', () => {
  console.log('listening on https://127.0.0.1:3443')
})
