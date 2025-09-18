# Decentralized Trade Credit System

A Clarity smart contract for issuing and managing trade credits between verified businesses on the Stacks blockchain.

## Overview

The Decentralized Trade Credit System enables businesses to issue, transfer, and redeem trade credits in a trustless, blockchain-based environment. This system facilitates B2B transactions by allowing businesses to extend credit to each other without traditional financial intermediaries.

## Features

- **Business Verification**: Only verified businesses can participate in the credit system
- **Credit Issuance**: Businesses can issue trade credits to other verified businesses
- **Credit Redemption**: Recipients can redeem credits when needed
- **Credit Transfer**: Partial or full transfer of credits to other businesses
- **Credit Limits**: Configurable credit limits for each business
- **Expiration Management**: Credits have configurable validity periods
- **Relationship Tracking**: Maintains transaction history and trust scores between businesses
- **Credit Cancellation**: Issuers can cancel unredeemed credits

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u1001)`: User lacks required permissions
- `ERR-INVALID-AMOUNT (u1002)`: Invalid credit amount
- `ERR-CREDIT-NOT-FOUND (u1003)`: Credit ID does not exist
- `ERR-INSUFFICIENT-BALANCE (u1004)`: Insufficient credit balance
- `ERR-CREDIT-EXPIRED (u1005)`: Credit has expired
- `ERR-CREDIT-ALREADY-REDEEMED (u1006)`: Credit has already been redeemed
- `ERR-BUSINESS-NOT-VERIFIED (u1007)`: Business is not verified
- `ERR-INVALID-EXPIRY (u1008)`: Invalid expiration period
- `ERR-SELF-CREDIT-PROHIBITED (u1009)`: Cannot issue credit to self
- `ERR-CREDIT-LIMIT-EXCEEDED (u1010)`: Credit limit exceeded

### System Parameters
- `MAX-CREDIT-AMOUNT`: Maximum credit amount (10,000 STX equivalent)
- `DEFAULT-CREDIT-VALIDITY`: Default validity period (180 days in blocks)

## Data Structures

### Business Verification
```clarity
{
    verified: bool,
    verification-date: uint,
    business-name: (string-ascii 100),
    credit-rating: uint
}
```

### Trade Credit
```clarity
{
    issuer: principal,
    recipient: principal,
    amount: uint,
    issued-at: uint,
    expires-at: uint,
    redeemed: bool,
    redeemed-at: (optional uint),
    memo: (string-ascii 500)
}
```

### Business Relationship
```clarity
{
    total-credits-issued: uint,
    total-credits-redeemed: uint,
    last-transaction: uint,
    trust-score: uint
}
```

## Public Functions

### Administrative Functions

#### `verify-business`
Verifies a business to participate in the credit system (contract owner only).
```clarity
(verify-business (business principal) (business-name (string-ascii 100)) (initial-credit-limit uint))
```

#### `set-credit-limit`
Updates the credit limit for a verified business (contract owner only).
```clarity
(set-credit-limit (business principal) (new-limit uint))
```

### Credit Management Functions

#### `issue-credit`
Issues a new trade credit to another verified business.
```clarity
(issue-credit (recipient principal) (amount uint) (validity-blocks uint) (memo (string-ascii 500)))
```

#### `redeem-credit`
Redeems an active trade credit (recipient only).
```clarity
(redeem-credit (credit-id uint))
```

#### `transfer-credit`
Transfers credit (partial or full) to another verified business.
```clarity
(transfer-credit (credit-id uint) (new-recipient principal) (transfer-amount uint))
```

#### `cancel-credit`
Cancels an unredeemed credit (issuer only).
```clarity
(cancel-credit (credit-id uint))
```

## Read-Only Functions

### `get-business-verification`
Returns verification status and details for a business.
```clarity
(get-business-verification (business principal))
```

### `get-trade-credit`
Returns details of a specific trade credit.
```clarity
(get-trade-credit (credit-id uint))
```

### `get-credit-balance`
Returns the outstanding credit balance for a business.
```clarity
(get-credit-balance (business principal))
```

### `get-credit-limit`
Returns the credit limit for a business.
```clarity
(get-credit-limit (business principal))
```

### `get-business-relationship`
Returns transaction history between two businesses.
```clarity
(get-business-relationship (issuer principal) (recipient principal))
```

### `get-contract-stats`
Returns overall contract statistics.
```clarity
(get-contract-stats)
```

### `is-credit-valid`
Checks if a credit is valid and unexpired.
```clarity
(is-credit-valid (credit-id uint))
```

## Usage Examples

### 1. Business Verification
```clarity
;; Contract owner verifies a business
(contract-call? .trade-credit-system verify-business 'SP1BUSINESS "Acme Corp" u50000)
```

### 2. Issuing Credit
```clarity
;; Issue 1000 STX credit valid for 30 days
(contract-call? .trade-credit-system issue-credit 'SP2BUSINESS u1000000000 u4320 "Payment for services")
```

### 3. Redeeming Credit
```clarity
;; Redeem credit with ID 1
(contract-call? .trade-credit-system redeem-credit u1)
```

### 4. Transferring Credit
```clarity
;; Transfer 500 STX from credit ID 1 to another business
(contract-call? .trade-credit-system transfer-credit u1 'SP3BUSINESS u500000000)
```

## Security Considerations

1. **Verification Requirement**: Only verified businesses can participate
2. **Credit Limits**: Businesses cannot exceed their assigned credit limits
3. **Self-Credit Prevention**: Businesses cannot issue credits to themselves
4. **Expiration Enforcement**: Expired credits cannot be redeemed
5. **Authorization Checks**: Only authorized parties can perform specific actions
6. **Balance Validation**: Ensures sufficient balance before redemption

## Installation and Deployment

1. Deploy the contract to the Stacks blockchain
2. The deployer becomes the contract owner
3. Verify businesses using the `verify-business` function
4. Set appropriate credit limits for each business
5. Businesses can begin issuing and managing trade credits

## Business Logic

### Credit Lifecycle
1. **Issuance**: Verified business issues credit to another verified business
2. **Active Period**: Credit remains valid until expiration or redemption
3. **Transfer** (Optional): Credit can be transferred to other businesses
4. **Redemption**: Recipient redeems credit, reducing issuer's balance
5. **Expiration/Cancellation**: Unused credits expire or can be cancelled

### Trust Scoring
The system maintains trust scores between businesses based on transaction history, helping establish creditworthiness over time.