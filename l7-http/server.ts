import { createServer } from 'node:http'

const sites = new Map([
  ['a.example.test', 'site A'],
  ['b.example.test', 'site B'],
])

const server = createServer((req, res) => {
  console.log(`${req.method} ${req.url} Host: ${req.headers.host}`)

  // Host ヘッダーは「名前:ポート」の形もあるので、名前だけを取り出す
  const name = (req.headers.host ?? '').split(':')[0].toLowerCase()
  const site = sites.get(name)

  if (site === undefined) {
    res.writeHead(404, { 'Content-Type': 'text/plain' })
    res.end('unknown host\n')
    return
  }

  if (req.url?.startsWith('/api')) {
    res.writeHead(200, { 'Content-Type': 'application/json' })
    res.end(JSON.stringify({ site }) + '\n')
    return
  }

  res.writeHead(200, { 'Content-Type': 'text/plain' })
  res.end(`${site}\n`)
})

server.listen(3100, '127.0.0.1', () => {
  console.log('listening on http://127.0.0.1:3100')
})
