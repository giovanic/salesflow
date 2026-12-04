import { useState } from 'react'
import { screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { TagInput } from './TagInput'

function Harness({ initial }: { initial: string[] }) {
  const [tags, setTags] = useState(initial)
  return <><TagInput value={tags} onChange={setTags} /><output>{tags.join('|')}</output></>
}

describe('TagInput', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('adiciona com Enter ou vírgula, ignora repetidas e remove pelo botão', async () => {
    mockFetch({ 'GET /api/v1/tags': { status: 200, body: { data: [] } } })
    const user = userEvent.setup()
    renderPage(<Harness initial={['VIP']} />, { me: buildMe() })

    const input = screen.getByLabelText('Tags')
    await user.type(input, 'Inbound{Enter}vip,Evento,')
    expect(document.querySelector('output')?.textContent).toBe('VIP|Inbound|Evento')

    await user.click(screen.getByRole('button', { name: 'Remover tag Inbound' }))
    expect(document.querySelector('output')?.textContent).toBe('VIP|Evento')
  })
})
