import { createSocket } from 'node:dgram'

// 使い方: node send.ts <ポート番号> [--connect]
// 同じ宛先に2回送り、何がエラーになるかを表示する。
// --connect を付けると、connect() で相手を固定してから送る
const port = Number(process.argv[2] ?? 3200)
const useConnect = process.argv.includes('--connect')
const socket = createSocket('udp4')

socket.on('message', (message) => {
  console.log(`返事: ${JSON.stringify(message.toString())}`)
})
socket.on('error', (err: NodeJS.ErrnoException) => {
  console.log(`error イベント: ${err.code}`)
})

const send = (label: string) => {
  const done = (err: Error | null) => {
    const code = (err as NodeJS.ErrnoException | null)?.code
    console.log(`${label}: ${code ? `送信に失敗（${code}）` : '送信できた'}`)
  }
  if (useConnect) {
    socket.send(`${label}\n`, done)
  } else {
    socket.send(`${label}\n`, port, '127.0.0.1', done)
  }
}

const run = () => {
  send('1回目')
  setTimeout(() => send('2回目'), 500)
  setTimeout(() => socket.close(), 1000)
}

if (useConnect) {
  socket.connect(port, '127.0.0.1', run)
} else {
  run()
}
