# TaxDAO

Citizen voting protocol for property assessment challenges enabling decentralized tax dispute resolution and fairness-based valuation review oracles.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

TaxDAO is a decentralized autonomous organization built on the Stacks blockchain that enables citizens to challenge property tax assessments through a community-driven voting mechanism. The protocol leverages a network of registered oracles (fairness reviewers) who evaluate property valuation disputes and vote on the legitimacy of challenges.

The system creates an impartial, transparent process for property owners to contest assessments they believe are unfair, with economic incentives aligned to encourage honest participation from all parties.

## Features

### Core Functionality

- **Property Assessment Challenges**: Property owners can submit challenges to dispute their current property valuations with supporting evidence
- **Oracle-Based Voting System**: Registered oracles review challenges and vote on whether proposed valuations are fair
- **Stake-Based Incentives**: Challengers must stake STX tokens, creating economic alignment and preventing spam
- **Automated Resolution**: Challenges are automatically resolved based on voting outcomes after the voting period ends
- **Property History Tracking**: Complete history of challenges and valuations for each property

### Governance Features

- **Oracle Registration**: Community members can register as oracles by paying a registration fee
- **Reputation System**: Oracles accumulate reputation scores based on voting accuracy
- **Quorum Requirements**: Minimum oracle participation required for valid challenge resolution
- **Protocol Treasury**: Fees and penalties are collected in a treasury for protocol sustainability

### Economic Model

- **Challenger Stakes**: Minimum 1 STX stake required to submit challenges
- **Stake Refunds**: Full refund for approved challenges, 80% refund for rejected challenges
- **Oracle Registration Fee**: 5 STX fee to become a registered oracle
- **Treasury Accumulation**: 20% penalty from rejected challenges goes to protocol treasury

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Bitcoin L2 with smart contracts |
| Language | Clarity | Decidable smart contract language |
| Version | 1.0.0 | Initial release |
| Minimum Stake | 1,000,000 micro-STX (1 STX) | Required to submit challenge |
| Voting Period | 1,440 blocks (~10 days) | Time window for oracle voting |
| Quorum Threshold | 30% | Minimum oracle participation |
| Approval Threshold | 60% | Votes needed to approve challenge |
| Oracle Registration Fee | 5,000,000 micro-STX (5 STX) | Cost to become an oracle |

### Data Structures

**Challenges**
- `challenge-id`: Unique identifier
- `challenger`: Principal address of the challenger
- `property-id`: 64-character ASCII property identifier
- `current-valuation`: Current assessed value
- `proposed-valuation`: Challenger's proposed fair value
- `evidence-hash`: 32-byte hash of supporting evidence
- `stake-amount`: STX staked by challenger
- `status`: active | approved | rejected
- `votes-for` / `votes-against`: Vote tallies
- `final-valuation`: Resolved valuation after voting

**Oracles**
- `registered-at`: Block height of registration
- `reputation-score`: Starting at 100
- `total-votes`: Cumulative votes cast
- `accurate-votes`: Votes aligned with outcomes
- `is-active`: Oracle status flag

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/TaxDAO.git
cd TaxDAO
```

2. Install dependencies:

```bash
cd TaxDAO_contract
npm install
```

3. Verify the Clarinet configuration:

```bash
clarinet check
```

4. Run the test suite:

```bash
npm test
```

## Usage

### For Property Owners (Challengers)

#### Submit a Property Assessment Challenge

```clarity
(contract-call? .TaxDAO submit-challenge
    "PROP-12345-ABC"           ;; property-id
    u500000000000              ;; current-valuation (500,000 STX)
    u400000000000              ;; proposed-valuation (400,000 STX)
    0x1234...                  ;; evidence-hash (32-byte SHA256)
    u5000000                   ;; stake-amount (5 STX)
)
```

#### Check Challenge Status

```clarity
(contract-call? .TaxDAO get-challenge u1)
```

#### Claim Stake After Resolution

```clarity
(contract-call? .TaxDAO claim-stake u1)
```

### For Oracles (Fairness Reviewers)

#### Register as an Oracle

```clarity
(contract-call? .TaxDAO register-oracle)
```

#### Vote on a Challenge

```clarity
(contract-call? .TaxDAO vote-on-challenge
    u1                         ;; challenge-id
    true                       ;; support (true = approve, false = reject)
    u420000000000              ;; proposed-value (oracle's valuation opinion)
)
```

### For Anyone

#### Resolve a Challenge (After Voting Period)

```clarity
(contract-call? .TaxDAO resolve-challenge u1)
```

#### Query Protocol Information

```clarity
;; Get voting statistics
(contract-call? .TaxDAO get-voting-stats u1)

;; Check if voting is open
(contract-call? .TaxDAO is-voting-open u1)

;; Get protocol parameters
(contract-call? .TaxDAO get-protocol-params)

;; Get property history
(contract-call? .TaxDAO get-property-history "PROP-12345-ABC")
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-oracle` | None | Register caller as an oracle (requires 5 STX fee) |
| `submit-challenge` | `property-id`, `current-valuation`, `proposed-valuation`, `evidence-hash`, `stake-amount` | Submit a new property assessment challenge |
| `vote-on-challenge` | `challenge-id`, `support`, `proposed-value` | Cast vote on an active challenge (oracles only) |
| `resolve-challenge` | `challenge-id` | Finalize challenge after voting period ends |
| `claim-stake` | `challenge-id` | Withdraw stake after challenge resolution |
| `deactivate-oracle` | `oracle-address` | Remove an oracle (admin only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-challenge` | `challenge-id` | Full challenge details |
| `get-vote` | `challenge-id`, `voter` | Vote details for specific voter |
| `get-oracle` | `oracle-address` | Oracle registration data |
| `is-active-oracle` | `oracle-address` | Boolean oracle status |
| `get-property-history` | `property-id` | Property challenge history |
| `get-total-challenges` | None | Total challenge count |
| `get-total-oracles` | None | Active oracle count |
| `get-treasury-balance` | None | Protocol treasury balance |
| `is-voting-open` | `challenge-id` | Boolean voting status |
| `get-voting-stats` | `challenge-id` | Vote counts and status |
| `get-protocol-params` | None | Protocol configuration values |
| `get-claim-status` | `challenge-id` | Claim status for challenge |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR-NOT-AUTHORIZED` | Caller lacks permission for action |
| u101 | `ERR-CHALLENGE-NOT-FOUND` | Challenge ID does not exist |
| u102 | `ERR-CHALLENGE-ALREADY-EXISTS` | Duplicate challenge submitted |
| u103 | `ERR-VOTING-CLOSED` | Voting period has ended |
| u104 | `ERR-VOTING-OPEN` | Voting period still active |
| u105 | `ERR-ALREADY-VOTED` | Oracle has already voted on challenge |
| u106 | `ERR-INSUFFICIENT-STAKE` | Stake below minimum requirement |
| u107 | `ERR-INVALID-VALUATION` | Proposed valuation is invalid |
| u108 | `ERR-CHALLENGE-NOT-RESOLVED` | Challenge not yet finalized |
| u109 | `ERR-ALREADY-CLAIMED` | Stake already withdrawn |
| u110 | `ERR-NOT-ORACLE` | Caller is not a registered oracle |
| u111 | `ERR-ORACLE-ALREADY-REGISTERED` | Address already registered as oracle |
| u112 | `ERR-INVALID-VOTE` | Vote parameters invalid |

## Deployment Guide

### Local Development (Devnet)

1. Start a local Clarinet console:

```bash
cd TaxDAO_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet wallet in `settings/Devnet.toml`

2. Deploy to testnet:

```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer (Testnet)](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production configuration

2. Ensure sufficient STX for deployment fees

3. Deploy to mainnet:

```bash
clarinet deploy --mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Steps

1. **Initialize Oracle Network**: Recruit initial oracles to register with the protocol
2. **Monitor Treasury**: Track protocol treasury for sustainability
3. **Community Governance**: Establish processes for parameter updates

## Security Notes

### Contract Security

- **Immutable Ownership**: The contract owner is set at deployment and cannot be changed
- **Stake Protection**: Challenger stakes are held in the contract until resolution
- **Time-Locked Voting**: Voting periods are enforced by block height, preventing manipulation
- **Single Vote Enforcement**: Each oracle can only vote once per challenge

### Economic Security

- **Minimum Stake Requirement**: Prevents spam challenges with 1 STX minimum
- **Quorum Requirements**: 30% oracle participation prevents minority capture
- **Supermajority Approval**: 60% approval threshold ensures broad consensus
- **Penalty Mechanism**: 20% stake penalty discourages frivolous challenges

### Operational Security

- **Evidence Hashing**: Only evidence hashes are stored on-chain, preserving privacy
- **Oracle Reputation**: Voting history is tracked for accountability
- **Admin Controls**: Limited admin functions (only oracle deactivation)

### Recommendations

1. **Before Submitting Challenges**:
   - Gather comprehensive evidence of property overvaluation
   - Calculate appropriate proposed valuation based on comparable properties
   - Ensure sufficient STX balance for stake plus transaction fees

2. **For Oracles**:
   - Review all evidence thoroughly before voting
   - Provide accurate proposed valuations to maintain reputation
   - Participate consistently to maintain quorum

3. **General Users**:
   - Verify contract address before interaction
   - Use official interfaces when available
   - Monitor challenge status and claim stakes promptly after resolution

### Known Limitations

- Voting period cannot be extended once challenge is submitted
- Oracle reputation scores are tracked but not yet utilized in vote weighting
- No mechanism for appealing resolved challenges
- Property IDs must be standardized externally

## License

This project is open source. See the LICENSE file for details.

---

Built on [Stacks](https://www.stacks.co/) | Powered by [Clarity](https://clarity-lang.org/)
