import type {
  CreateDisputeInput,
  DisputeMessage,
  DisputeRecord,
  PaginatedMessages,
  UpdateDisputeInput,
} from '~/utils/dispute'

export function useDispute() {
  const { authenticatedFetch } = useAuth()

  async function createDispute(input: CreateDisputeInput): Promise<DisputeRecord> {
    return authenticatedFetch<DisputeRecord>('/api/disputes/', {
      method: 'POST',
      body: JSON.stringify({
        ...input,
        escrow_id: Number(input.escrow_id),
      }),
    })
  }

  async function listDisputes(params: Record<string, string | number | boolean> = {}): Promise<DisputeRecord[]> {
    const query = new URLSearchParams()
    for (const [key, value] of Object.entries(params)) {
      query.set(key, String(value))
    }
    const suffix = query.toString() ? `?${query.toString()}` : ''
    return authenticatedFetch<DisputeRecord[]>(`/api/disputes/${suffix}`)
  }

  async function getDisputeByEscrow(escrowId: number | bigint): Promise<DisputeRecord | null> {
    const rows = await listDisputes({ escrow_id: Number(escrowId) })
    return rows[0] ?? null
  }

  async function getDispute(id: number): Promise<DisputeRecord> {
    return authenticatedFetch<DisputeRecord>(`/api/disputes/${id}/`)
  }

  async function updateDispute(id: number, input: UpdateDisputeInput): Promise<DisputeRecord> {
    return authenticatedFetch<DisputeRecord>(`/api/disputes/${id}/`, {
      method: 'PATCH',
      body: JSON.stringify(input),
    })
  }

  async function claimDispute(id: number): Promise<DisputeRecord> {
    return authenticatedFetch<DisputeRecord>(`/api/disputes/${id}/claim/`, { method: 'POST' })
  }

  async function listArbitratorDisputes(): Promise<DisputeRecord[]> {
    return authenticatedFetch<DisputeRecord[]>('/api/arbitrator/disputes/')
  }

  async function listMessages(disputeId: number): Promise<DisputeMessage[]> {
    const page = await authenticatedFetch<PaginatedMessages>(`/api/disputes/${disputeId}/messages/`)
    return page.results
  }

  return {
    createDispute,
    listDisputes,
    getDisputeByEscrow,
    getDispute,
    updateDispute,
    claimDispute,
    listArbitratorDisputes,
    listMessages,
  }
}
