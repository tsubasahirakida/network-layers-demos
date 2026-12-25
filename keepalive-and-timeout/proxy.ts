import { createServer } from 'node:http'
import type { ServerResponse } from 'node:http'
import { connect } from 'node:net'
import type { Socket } from 'node:net'

// 後ろへの接続を1本だけ持ち、使い回す中継。
// 本文のない GET を1つずつ扱う学習用のコードで、同時に2つ来る場合は考えていない
const IDLE_TIMEOUT = 8000

type Upstream = {
  socket: Socket
  onData: (chunk: Buffer) => void
}

let upstream: Upstream | null = null
let idleTimer: NodeJS.Timeout | undefined

function discard(target: Upstream) {
  clearTimeout(idleTimer)
  target.socket.destroy()
  if (upstream === target) upstream = null
}

function openUpstream(): Upstream {
  const socket = connect({
    port: 3100,
    host: '127.0.0.1',
    // onread で受け取ると、pause() で OS からの読み取りそのものが止まる
    onread: {
      buffer: Buffer.alloc(64 * 1024),
      callback: (length, buffer) => {
        target.onData(Buffer.from(buffer.subarray(0, length)))
        return true
      },
    },
  })
  const target: Upstream = { socket, onData: () => {} }
  // 使っていない間のエラーでプロセスが落ちないようにする
  socket.on('error', () => {})
  socket.on('connect', () => {
    console.log(`後ろへ新しい接続（こちらのポート ${socket.localPort}）`)
  })
  return target
}

function forward(path: string, res: ServerResponse) {
  clearTimeout(idleTimer)
  const reused = upstream !== null
  if (upstream) {
    console.log(`前の接続を使い回す（こちらのポート ${upstream.socket.localPort}）`)
  }
  const target = upstream ?? openUpstream()
  upstream = target
  const { socket } = target

  let received = Buffer.alloc(0)

  const cleanup = () => {
    target.onData = () => {}
    socket.removeListener('end', onEnd)
    socket.removeListener('error', onError)
  }

  const fail = (reason: string) => {
    cleanup()
    discard(target)
    console.log(`502 を返す: ${reason}`)
    res.writeHead(502, { 'Content-Type': 'text/plain' })
    res.end('Bad Gateway\n')
  }

  const onEnd = () => fail('後ろが返事をせずに接続を閉じた')
  const onError = (err: NodeJS.ErrnoException) => fail(`後ろとの接続で ${err.code}`)

  target.onData = (chunk) => {
    received = Buffer.concat([received, chunk])
    const headerEnd = received.indexOf('\r\n\r\n')
    if (headerEnd === -1) return
    const head = received.subarray(0, headerEnd).toString()
    const length = Number(/content-length: (\d+)/i.exec(head)?.[1] ?? 0)
    const body = received.subarray(headerEnd + 4)
    if (body.length < length) return

    cleanup()
    // ここで読むのを止める。後ろが接続を閉じても、次に使うまで気づかない
    socket.pause()
    idleTimer = setTimeout(() => {
      console.log(`${IDLE_TIMEOUT}ms 使わなかったので、後ろとの接続を閉じる`)
      discard(target)
    }, IDLE_TIMEOUT)

    res.writeHead(Number(head.split(' ')[1]), { 'Content-Type': 'text/plain' })
    res.end(body)
  }

  socket.on('end', onEnd)
  socket.on('error', onError)
  socket.write(`GET ${path} HTTP/1.1\r\nHost: 127.0.0.1:3100\r\n\r\n`)
  // 使い回すときは、送ってから読み取りを再開する。少し待つのは、後ろからの RST が
  // 届いてから読み、毎回同じ結果（ECONNRESET）にするため。新しい接続は最初から読んでいる
  if (reused) setTimeout(() => socket.resume(), 100)
}

createServer((req, res) => {
  forward(req.url ?? '/', res)
}).listen(3101, '127.0.0.1', () => {
  console.log(`proxy: http://127.0.0.1:3101 -> 127.0.0.1:3100 (idle timeout=${IDLE_TIMEOUT})`)
})
