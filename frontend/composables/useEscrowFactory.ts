import { Contract, JsonRpcProvider } from 'ethers'
import { escrowFactoryAbi } from '~/abis/escrowFactory'
import { arbitratorRegistryAbi } from '~/abis/arbitratorRegistry'
import { EscrowState, FeeModel, type EscrowData } from '~/utils/escrow'

const ERROR_MESSAGES: Record<string, string> = {
  InvalidAddress: 'Invalid address supplied.',
  InvalidAmount: 'Amount must be greater than zero.',
  InvalidState: 'The escrow is not in a valid state for this action.',
  Unauthorized: 'You are not authorized to perform this action.',
  InvalidFeeModel: 'Unsupported fee model.',
  InvalidResolution: 'Unsupported resolution.',
  InvalidSplitBps: 'Split value must be between 0 and 10000.',
  InvalidFeeBps: 'Protocol fee exceeds the allowed maximum.',
  InvalidValue: 'The amount of ETH sent does not match the required value.',
  TransferFailed: 'Native transfer failed.',
  EscrowExpired: 'This escrow has expired and can no longer be funded.',
  ZeroWithdrawal: 'There is nothing to withdraw for this token.',
  InsufficientFeeBalance: 'Withdrawal exceeds the accrued fee balance.',
}

// Extracts a human-friendly message from an ethers error, decoding custom errors when possible.
export function parseContractError(e: unknown): string {
  const err = e as { revert?: { name?: string }; reason?: string; shortMessage?: string; code?: string; message?: string }
  const revertName = err?.revert?.name
  if (revertName && ERROR_MESSAGES[revertName]) return ERROR_MESSAGES[revertName]
  if (err?.code === 'ACTION_REJECTED') return 'Transaction rejected in wallet.'
  return err?.reason || err?.shortMessage || err?.message || 'Transaction failed.'
}

function normalizeEscrow(raw: {
  id: bigint
  buyer: string
  seller: string
  token: string
  amount: bigint
  protocolFee: bigint
  disputeFee: bigint
  state: bigint
  createdAt: bigint
  updatedAt: bigint
  sellerAccepted: boolean
  disputed: boolean
  feeModel: bigint
  descriptionHash: string
  expiry: bigint
}): EscrowData {
  return {
    id: raw.id,
    buyer: raw.buyer,
    seller: raw.seller,
    token: raw.token,
    amount: raw.amount,
    protocolFee: raw.protocolFee,
    disputeFee: raw.disputeFee,
    state: Number(raw.state) as EscrowState,
    createdAt: raw.createdAt,
    updatedAt: raw.updatedAt,
    sellerAccepted: raw.sellerAccepted,
    disputed: raw.disputed,
    feeModel: Number(raw.feeModel) as FeeModel,
    descriptionHash: raw.descriptionHash,
    expiry: raw.expiry,
  }
}

export function useEscrowFactory() {
  const config = useRuntimeConfig()
  const wallet = useWalletStore()
  const factoryAddress = config.public.escrowFactoryAddress
  const registryAddress = config.public.arbitratorRegistryAddress

  const readProvider = new JsonRpcProvider(config.public.rpcUrl)

  function readContract(): Contract {
    return new Contract(factoryAddress, escrowFactoryAbi, readProvider)
  }

  function registryReadContract(): Contract {
    return new Contract(registryAddress, arbitratorRegistryAbi, readProvider)
  }

  async function writeContract(): Promise<Contract> {
    const signer = await wallet.getSigner()
    return new Contract(factoryAddress, escrowFactoryAbi, signer)
  }

  async function registryWriteContract(): Promise<Contract> {
    const signer = await wallet.getSigner()
    return new Contract(registryAddress, arbitratorRegistryAbi, signer)
  }

  return {
    factoryAddress,
    registryAddress,
    readProvider,
    readContract,
    registryReadContract,
    writeContract,
    registryWriteContract,
    normalizeEscrow,
    parseContractError,
  }
}
