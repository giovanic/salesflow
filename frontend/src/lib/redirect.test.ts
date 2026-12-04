import { safeNext } from './redirect'

describe('safeNext', () => {
  it('aceita caminhos internos', () => {
    expect(safeNext('/configuracoes/membros?x=1')).toBe('/configuracoes/membros?x=1')
  })

  it.each(['https://malicioso.com', '//malicioso.com', '/\\malicioso.com', 'javascript:alert(1)', null, ''])(
    'recusa %s e usa o padrão',
    (value) => {
      expect(safeNext(value as string | null, '/inicio')).toBe('/inicio')
    },
  )
})
