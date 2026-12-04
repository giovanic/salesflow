import { api, ApiError, setUnauthorizedListener } from './api'
import { mockFetch } from '@/test/utils'

afterEach(() => {
  vi.unstubAllGlobals()
  setUnauthorizedListener(null)
})

describe('api', () => {
  it('devolve o campo data e envia JSON com cookie da mesma origem', async () => {
    const { fetchMock, calls } = mockFetch({ 'POST /api/v1/roles': { status: 201, body: { data: { id: 'r1' } } } })
    await expect(api.post('/roles', { name: 'X' })).resolves.toEqual({ id: 'r1' })
    expect(calls[0].body).toEqual({ name: 'X' })
    expect(fetchMock.mock.calls[0][1]).toMatchObject({ credentials: 'same-origin' })
  })

  it('converte o envelope de erro em ApiError com erros por campo', async () => {
    mockFetch({
      'POST /api/v1/organizations': {
        status: 422,
        body: { error: { code: 'validation_failed', message: 'Nome curto', details: { name: ['é muito curto'] } } },
      },
    })
    const error = (await api.post('/organizations', {}).catch((e: unknown) => e)) as ApiError
    expect(error).toBeInstanceOf(ApiError)
    expect(error).toMatchObject({ status: 422, code: 'validation_failed', message: 'Nome curto' })
    expect(error.fieldErrors()).toEqual({ name: 'é muito curto' })
  })

  it('avisa a aplicação quando a sessão expira (401)', async () => {
    mockFetch({ 'GET /api/v1/me': { status: 401, body: { error: { code: 'unauthenticated', message: 'Faça login' } } } })
    const listener = vi.fn()
    setUnauthorizedListener(listener)
    await expect(api.get('/me')).rejects.toMatchObject({ code: 'unauthenticated' })
    expect(listener).toHaveBeenCalledOnce()
  })

  it('trata falha de rede com mensagem amigável', async () => {
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('Failed to fetch')))
    await expect(api.get('/me')).rejects.toMatchObject({ code: 'network_error' })
  })
})

describe('respostas 202', () => {
  it('devolve o recurso quando há corpo e undefined quando não há', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({ data: { id: 'e1' } }), { status: 202 })))
    await expect(api.post('/data_exports', {})).resolves.toEqual({ id: 'e1' })
    vi.stubGlobal('fetch', vi.fn(async () => new Response(null, { status: 202 })))
    await expect(api.post('/auth/passwords', {})).resolves.toBeUndefined()
  })
})
