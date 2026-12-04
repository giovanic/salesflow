const MAILPIT_URL = process.env.MAILPIT_URL ?? 'http://localhost:8026'

type MessageSummary = { ID: string; To: Array<{ Address: string }>; Subject: string }

/** Espera o e-mail chegar no Mailpit e devolve o primeiro link do SalesFlow no corpo. */
export async function waitForLink(to: string, pattern: RegExp, timeoutMs = 20_000): Promise<string> {
  const deadline = Date.now() + timeoutMs
  while (Date.now() < deadline) {
    const response = await fetch(`${MAILPIT_URL}/api/v1/search?query=${encodeURIComponent(`to:"${to}"`)}`)
    const { messages } = (await response.json()) as { messages: MessageSummary[] }
    for (const message of messages ?? []) {
      const detail = (await (await fetch(`${MAILPIT_URL}/api/v1/message/${message.ID}`)).json()) as { Text: string }
      const match = detail.Text.match(pattern)
      if (match) return match[0]
    }
    await new Promise((resolve) => setTimeout(resolve, 500))
  }
  throw new Error(`E-mail para ${to} não chegou em ${timeoutMs}ms`)
}
