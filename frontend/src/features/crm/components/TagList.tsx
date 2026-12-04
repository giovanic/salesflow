import { ColorBadge } from '@/components/ui'
import type { TagRef } from '@/lib/types'

export function TagList({ tags }: { tags: TagRef[] }) {
  if (tags.length === 0) return null
  return (
    <div className="flex flex-wrap gap-1">
      {tags.map((tag) => <ColorBadge key={tag.id} color={tag.color}>{tag.name}</ColorBadge>)}
    </div>
  )
}
