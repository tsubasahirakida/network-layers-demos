import { createSocket } from 'node:dgram'

const server = createSocket('udp4')

server.on('message', (message, from) => {
  console.log(
    `${from.address}:${from.port} から ${message.length} バイト: ${JSON.stringify(message.toString())}`,
  )
  server.send(message, from.port, from.address)
})

server.bind(3200, '127.0.0.1', () => {
  console.log('listening on udp://127.0.0.1:3200')
})
