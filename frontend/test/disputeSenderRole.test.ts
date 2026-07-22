import { describe, expect, it } from 'vitest'

import { DISPUTE_SENDER_LABELS, disputeSenderRole, type DisputeRecord } from '../utils/dispute'

const dispute: Pick<DisputeRecord, 'buyer_address' | 'seller_address' | 'assigned_arbitrator'> = {
  buyer_address: '0xBuyer0000000000000000000000000000000001',
  seller_address: '0xSeller0000000000000000000000000000000001',
  assigned_arbitrator: {
    wallet_address: '0xArb0000000000000000000000000000000000001',
    role: 'arbitrator',
    created_at: '2026-01-01T00:00:00Z',
  },
}

describe('disputeSenderRole', () => {
  it('identifies buyer, seller, and arbitrator wallets', () => {
    expect(disputeSenderRole(dispute, dispute.buyer_address)).toBe('buyer')
    expect(disputeSenderRole(dispute, dispute.seller_address)).toBe('seller')
    expect(disputeSenderRole(dispute, dispute.assigned_arbitrator!.wallet_address)).toBe('arbitrator')
  })

  it('matches wallets case-insensitively', () => {
    expect(disputeSenderRole(dispute, dispute.buyer_address.toUpperCase())).toBe('buyer')
  })

  it('returns unknown for unrelated wallets', () => {
    expect(disputeSenderRole(dispute, '0xdead000000000000000000000000000000000001')).toBe('unknown')
  })

  it('exposes readable labels', () => {
    expect(DISPUTE_SENDER_LABELS.buyer).toBe('Buyer')
    expect(DISPUTE_SENDER_LABELS.seller).toBe('Seller')
    expect(DISPUTE_SENDER_LABELS.arbitrator).toBe('Arbitrator')
  })
})
