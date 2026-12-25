// Node.js の fetch で同じ失敗を起こし、ログに出る名前とコードを調べる
const urls = [
  'http://no-such-host.invalid/',
  'http://127.0.0.1:3999/',
  'http://192.0.2.1/',
  'http://127.0.0.1:3100/slow',
  'http://127.0.0.1:3100/close',
  'https://127.0.0.1:3100/',
  'https://127.0.0.1:3443/',
  'http://127.0.0.1:3100/error',
]

for (const url of urls) {
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(15_000) })
    console.log(`${url}  status=${res.status}`)
  } catch (error) {
    if (!(error instanceof Error)) throw error
    const cause = error.cause as { code?: string } | undefined
    console.log(`${url}  ${error.name}: ${error.message}  cause.code=${cause?.code}`)
  }
}
