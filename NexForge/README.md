# ⚙️ NexForge

**Industrial NFT token system on Stacks blockchain**

## Overview

NexForge is a streamlined NFT contract for industrial token management, supply chain tracking, and trading operations.

## Features

### 🔧 Core
- **Ops Minting**: Admin creates tokens
- **Public Minting**: Members mint their own
- **Batch Minting**: Up to 10 tokens at once

### 📦 Token Data
- **SKU**: Stock keeping unit
- **Line**: Production line
- **Dept**: Department
- **Attrs**: Attributes

### 🔒 Security
- **Lock**: Block transfers
- **Agents**: Delegate control
- **Move Grants**: Transfer rights

### 💰 Market
- Custom pricing
- 5% platform cut (max 20%)
- Auto payments
- Instant list/unlist

## Functions

### User
```clarity
(public-mint-token sku line dept attrs)
(move-token token-id sender recipient)
(list-token token-id price)
(buy-token token-id)
(activate-lock token-id)
(burn-token token-id)
```

### Admin
```clarity
(mint-token recipient sku line dept attrs)
(batch-mint recipient count base-sku line dept)
(add-ops-member user)
(set-unit-cost new-cost)
(set-cut-rate new-rate)
(pause-ops / resume-ops)
```

### Read
```clarity
(get-token-data token-id)
(token-balance-of holder)
(total-tokens-minted)
(get-token-ask token-id)
```

## Errors

| Code | Description |
|------|-------------|
| u100 | Ops only |
| u101 | Not holder |
| u102 | Not minted |
| u103 | Ops locked |
| u104 | Stock exceeded |
| u105 | Run limit exceeded |
| u106 | Ops offline |
| u107 | Invalid cut |
| u108 | Token exists |
| u109 | No units |
| u110 | Move blocked |

## Config

- **Stock**: 10,000 tokens
- **Cut**: 5% (0-20%)
- **Cost**: Free
- **Status**: Active

## Deploy

```bash
clarinet deploy --mainnet
clarinet test
```

---

**NexForge**: Industrial-grade NFTs. ⚙️📦