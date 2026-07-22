export interface DisputeRecord {
  id: number
  escrow_id: number
  buyer_address: string
  seller_address: string
  raised_by: string
  assigned_arbitrator: {
    wallet_address: string
    role: string
    created_at: string
  } | null
  status: 'open' | 'assigned' | 'resolved' | 'closed'
  resolution: number | null
  split_bps: number | null
  tx_hash: string
  created_at: string
  updated_at: string
}

export interface DisputeMessage {
  id: number
  dispute_id: number
  sender_wallet: string
  body: string
  created_at: string
}

export interface CreateDisputeInput {
  escrow_id: number | bigint
  buyer_address: string
  seller_address: string
  raised_by: string
  tx_hash?: string
}

export interface UpdateDisputeInput {
  status?: 'resolved' | 'closed'
  resolution?: number
  split_bps?: number
}

export interface PaginatedMessages {
  count: number
  next: string | null
  previous: string | null
  results: DisputeMessage[]
}

export function formatIsoTimestamp(value: string): string {
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return value
  return date.toLocaleString()
}
