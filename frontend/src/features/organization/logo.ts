/** Dobro do tamanho em que o logo aparece no e-mail (160 × 44), para ficar nítido em tela de alta densidade. */
const maxWidth = 320
const maxHeight = 88

/** Reduz sem deformar; nunca aumenta. */
export function fitLogo(width: number, height: number) {
  const scale = Math.min(maxWidth / width, maxHeight / height, 1)
  return { width: Math.max(1, Math.round(width * scale)), height: Math.max(1, Math.round(height * scale)) }
}

/** Converte a imagem escolhida em PNG pequeno: o formato que todo programa de e-mail mostra, com fundo transparente. */
export async function toLogoPng(file: File): Promise<Blob> {
  const image = await createImageBitmap(file)
  const canvas = document.createElement('canvas')
  Object.assign(canvas, fitLogo(image.width, image.height))
  const context = canvas.getContext('2d')
  if (!context) throw new Error('canvas indisponível')
  context.imageSmoothingQuality = 'high'
  context.drawImage(image, 0, 0, canvas.width, canvas.height)
  return new Promise((resolve, reject) => canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error('imagem inválida'))), 'image/png'))
}
