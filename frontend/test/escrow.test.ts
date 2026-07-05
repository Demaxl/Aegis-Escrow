import { describe, expect, it } from 'vitest'
import {
  EscrowState,
  FeeModel,
  NATIVE_TOKEN,
  availableActions,
  computeFundingRequired,
  escrowRole,
  formatAmount,
  isNativeToken,
  shortAddress,
  type EscrowData,
} from '~/utils/escrow'

const BUYER = '0x1111111111111111111111111111111111111111'
const SELLER = '0x2222222222222222222222222222222222222222'
const ARBITRATOR = '0x3333333333333333333333333333333333333333'

function makeEscrow(overrides: Partial<EscrowData> = {}): EscrowData {
  return {
    id: 0n,
    buyer: BUYER,
    seller: SELLER,
    token: NATIVE_TOKEN,
    amount: 1000n,
    protocolFee: 100n,
    disputeFee: 10n,
    state: EscrowState.CREATED,
    createdAt: 0n,
    updatedAt: 0n,
    sellerAccepted: false,
    disputed: false,
    feeModel: FeeModel.BUYER_PAYS,
    descriptionHash: '0x',
    expiry: 0n,
    ...overrides,
  }
}

describe('computeFundingRequired', () => {
  it('adds the full fee for BUYER_PAYS', () => {
    expect(computeFundingRequired(1000n, 100n, FeeModel.BUYER_PAYS)).toBe(1100n)
  })

  it('charges only the principal for SELLER_PAYS', () => {
    expect(computeFundingRequired(1000n, 100n, FeeModel.SELLER_PAYS)).toBe(1000n)
  })

  it('adds half the fee (rounded down) for SHARED', () => {
    expect(computeFundingRequired(1000n, 101n, FeeModel.SHARED)).toBe(1050n)
  })
})

describe('availableActions', () => {
  it('lets the buyer fund and cancel a CREATED escrow', () => {
    const escrow = makeEscrow({ state: EscrowState.CREATED })
    expect(availableActions(escrow, BUYER)).toEqual(['fund', 'cancel'])
    expect(availableActions(escrow, SELLER)).toEqual([])
  })

  it('lets the seller accept/reject and either party dispute a FUNDED escrow', () => {
    const escrow = makeEscrow({ state: EscrowState.FUNDED })
    expect(availableActions(escrow, SELLER)).toEqual(['accept', 'reject', 'raiseDispute'])
    expect(availableActions(escrow, BUYER)).toEqual(['cancel', 'raiseDispute'])
  })

  it('lets the seller mark delivered when ACCEPTED', () => {
    const escrow = makeEscrow({ state: EscrowState.ACCEPTED })
    expect(availableActions(escrow, SELLER)).toContain('markDelivered')
  })

  it('lets the buyer confirm receipt when DELIVERED', () => {
    const escrow = makeEscrow({ state: EscrowState.DELIVERED })
    expect(availableActions(escrow, BUYER)).toContain('confirmReceipt')
  })

  it('only exposes resolve to an arbitrator when DISPUTED', () => {
    const escrow = makeEscrow({ state: EscrowState.DISPUTED })
    expect(availableActions(escrow, ARBITRATOR, true)).toEqual(['resolve'])
    expect(availableActions(escrow, BUYER)).toEqual([])
  })

  it('exposes no actions in terminal states', () => {
    for (const state of [EscrowState.COMPLETED, EscrowState.RESOLVED, EscrowState.CANCELLED]) {
      expect(availableActions(makeEscrow({ state }), BUYER)).toEqual([])
    }
  })
})

describe('escrowRole', () => {
  it('resolves the connected account role', () => {
    const escrow = makeEscrow()
    expect(escrowRole(escrow, BUYER)).toBe('buyer')
    expect(escrowRole(escrow, SELLER)).toBe('seller')
    expect(escrowRole(escrow, ARBITRATOR, true)).toBe('arbitrator')
    expect(escrowRole(escrow, ARBITRATOR, false)).toBe('none')
  })
})

describe('formatting helpers', () => {
  it('formats token amounts with decimals and trims trailing zeros', () => {
    expect(formatAmount(1500000000000000000n, 18, 'ETH')).toBe('1.5 ETH')
    expect(formatAmount(1000000000000000000n, 18)).toBe('1')
    expect(formatAmount(0n, 18, 'ETH')).toBe('0 ETH')
  })

  it('shortens addresses', () => {
    expect(shortAddress(BUYER)).toBe('0x1111...1111')
    expect(shortAddress(null)).toBe('-')
  })

  it('detects the native token', () => {
    expect(isNativeToken(NATIVE_TOKEN)).toBe(true)
    expect(isNativeToken(BUYER)).toBe(false)
  })
})
