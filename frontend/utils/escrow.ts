export const NATIVE_TOKEN = '0x0000000000000000000000000000000000000000'

export enum EscrowState {
  NONE = 0,
  CREATED = 1,
  FUNDED = 2,
  ACCEPTED = 3,
  DELIVERED = 4,
  COMPLETED = 5,
  DISPUTED = 6,
  RESOLVED = 7,
  CANCELLED = 8,
}

export enum FeeModel {
  BUYER_PAYS = 0,
  SELLER_PAYS = 1,
  SHARED = 2,
}

export enum Resolution {
  REFUND_BUYER = 0,
  PAY_SELLER = 1,
  SPLIT = 2,
}

export interface EscrowData {
  id: bigint
  buyer: string
  seller: string
  token: string
  amount: bigint
  protocolFee: bigint
  disputeFee: bigint
  state: EscrowState
  createdAt: bigint
  updatedAt: bigint
  sellerAccepted: boolean
  disputed: boolean
  feeModel: FeeModel
  descriptionHash: string
  expiry: bigint
}

export type EscrowActionKey =
  | 'fund'
  | 'cancel'
  | 'accept'
  | 'reject'
  | 'markDelivered'
  | 'confirmReceipt'
  | 'raiseDispute'
  | 'resolve'

export const STATE_LABELS: Record<EscrowState, string> = {
  [EscrowState.NONE]: 'None',
  [EscrowState.CREATED]: 'Created',
  [EscrowState.FUNDED]: 'Funded',
  [EscrowState.ACCEPTED]: 'Accepted',
  [EscrowState.DELIVERED]: 'Delivered',
  [EscrowState.COMPLETED]: 'Completed',
  [EscrowState.DISPUTED]: 'Disputed',
  [EscrowState.RESOLVED]: 'Resolved',
  [EscrowState.CANCELLED]: 'Cancelled',
}

// Tailwind badge classes per state.
export const STATE_BADGE_CLASSES: Record<EscrowState, string> = {
  [EscrowState.NONE]: 'bg-slate-800 text-slate-300',
  [EscrowState.CREATED]: 'bg-sky-500/15 text-sky-300',
  [EscrowState.FUNDED]: 'bg-indigo-500/15 text-indigo-300',
  [EscrowState.ACCEPTED]: 'bg-violet-500/15 text-violet-300',
  [EscrowState.DELIVERED]: 'bg-amber-500/15 text-amber-300',
  [EscrowState.COMPLETED]: 'bg-emerald-500/15 text-emerald-300',
  [EscrowState.DISPUTED]: 'bg-rose-500/15 text-rose-300',
  [EscrowState.RESOLVED]: 'bg-teal-500/15 text-teal-300',
  [EscrowState.CANCELLED]: 'bg-slate-700 text-slate-400',
}

export const FEE_MODEL_LABELS: Record<FeeModel, string> = {
  [FeeModel.BUYER_PAYS]: 'Buyer pays fee',
  [FeeModel.SELLER_PAYS]: 'Seller pays fee',
  [FeeModel.SHARED]: 'Shared fee',
}

export const RESOLUTION_LABELS: Record<Resolution, string> = {
  [Resolution.REFUND_BUYER]: 'Refund buyer',
  [Resolution.PAY_SELLER]: 'Pay seller',
  [Resolution.SPLIT]: 'Split payment',
}

// Ordered lifecycle used for the status stepper.
export const LIFECYCLE_STEPS: EscrowState[] = [
  EscrowState.CREATED,
  EscrowState.FUNDED,
  EscrowState.ACCEPTED,
  EscrowState.DELIVERED,
  EscrowState.COMPLETED,
]

export function isNativeToken(token: string): boolean {
  return token.toLowerCase() === NATIVE_TOKEN
}

function buyerFeeShare(protocolFee: bigint): bigint {
  return protocolFee / 2n
}

// Mirrors FeeLib.fundingRequired: the total a buyer must deposit to fund an escrow.
export function computeFundingRequired(amount: bigint, protocolFee: bigint, feeModel: FeeModel): bigint {
  switch (feeModel) {
    case FeeModel.BUYER_PAYS:
      return amount + protocolFee
    case FeeModel.SELLER_PAYS:
      return amount
    case FeeModel.SHARED:
      return amount + buyerFeeShare(protocolFee)
    default:
      throw new Error('Invalid fee model')
  }
}

function sameAddress(a: string | null | undefined, b: string | null | undefined): boolean {
  if (!a || !b) return false
  return a.toLowerCase() === b.toLowerCase()
}

export type EscrowRole = 'buyer' | 'seller' | 'arbitrator' | 'none'

export function escrowRole(escrow: EscrowData, account: string | null, isArbitrator = false): EscrowRole {
  if (sameAddress(escrow.buyer, account)) return 'buyer'
  if (sameAddress(escrow.seller, account)) return 'seller'
  if (isArbitrator) return 'arbitrator'
  return 'none'
}

// Role- and state-aware list of actions the connected account may take.
export function availableActions(escrow: EscrowData, account: string | null, isArbitrator = false): EscrowActionKey[] {
  const isBuyer = sameAddress(escrow.buyer, account)
  const isSeller = sameAddress(escrow.seller, account)
  const actions: EscrowActionKey[] = []

  switch (escrow.state) {
    case EscrowState.CREATED:
      if (isBuyer) actions.push('fund', 'cancel')
      break
    case EscrowState.FUNDED:
      if (isSeller) actions.push('accept', 'reject')
      if (isBuyer) actions.push('cancel')
      if (isBuyer || isSeller) actions.push('raiseDispute')
      break
    case EscrowState.ACCEPTED:
      if (isSeller) actions.push('markDelivered')
      if (isBuyer || isSeller) actions.push('raiseDispute')
      break
    case EscrowState.DELIVERED:
      if (isBuyer) actions.push('confirmReceipt')
      if (isBuyer || isSeller) actions.push('raiseDispute')
      break
    case EscrowState.DISPUTED:
      if (isArbitrator) actions.push('resolve')
      break
    default:
      break
  }

  return actions
}

export function formatAmount(value: bigint, decimals: number, symbol?: string): string {
  const negative = value < 0n
  const abs = negative ? -value : value
  const base = 10n ** BigInt(decimals)
  const whole = abs / base
  const fraction = abs % base
  let text = whole.toString()
  if (fraction > 0n) {
    const frac = fraction.toString().padStart(decimals, '0').replace(/0+$/, '')
    text = `${text}.${frac}`
  }
  if (negative) text = `-${text}`
  return symbol ? `${text} ${symbol}` : text
}

export function shortAddress(address: string | null | undefined): string {
  if (!address) return '-'
  return `${address.slice(0, 6)}...${address.slice(-4)}`
}

export function formatTimestamp(seconds: bigint | number): string {
  const ms = Number(seconds) * 1000
  if (!ms) return '-'
  return new Date(ms).toLocaleString()
}
