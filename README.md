# NeighborGov

Local democracy contract enabling transparent community decision-making and HOA-alternative governance through tokenized neighborhood voting and fund allocation.

## Overview

NeighborGov is a decentralized governance smart contract built on the Stacks blockchain using Clarity. It provides communities with a transparent, on-chain mechanism for collective decision-making, fund management, and democratic participation without relying on traditional HOA structures.

## Features

### Membership System
- Open enrollment for community members via `join-neighborhood`
- Automatic governance token allocation (100 tokens) upon joining
- Member reputation and activity tracking
- Voluntary exit with token burning

### Proposal Management
- Create proposals for community decisions and funding requests
- Configurable proposal types (general, funding, policy)
- Time-bounded voting periods (~1 day / 144 blocks)
- Automatic status tracking (active, passed, failed)

### Voting Mechanism
- Token-weighted voting system
- 20% quorum requirement for valid proposals
- 51% approval threshold for passage
- One vote per member per proposal
- Vote delegation support

### Treasury Management
- Community-funded treasury through STX contributions
- Transparent fund allocation via passed proposals
- On-chain execution of funding disbursements

### Vote Delegation
- Delegate voting power to trusted community members
- Revoke delegation and reclaim tokens at any time
- Preserves democratic participation for less active members

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Bitcoin L2 with smart contract support |
| Language | Clarity | Decidable, non-Turing complete |
| Clarity Version | 3 | Latest Clarity version |
| Voting Period | 144 blocks | Approximately 1 day |
| Quorum | 20% | Minimum participation required |
| Approval Threshold | 51% | Majority needed to pass |
| Initial Token Grant | 100 | Tokens given to new members |

### Token: neighbor-token
- Fungible governance token
- Represents voting power
- Minted on membership join
- Burned on membership exit
- Transferable via delegation

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)
- Node.js 16+ (for testing frameworks)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/NeighborGov.git
cd NeighborGov
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Linux/Windows
# Visit https://github.com/hirosystems/clarinet/releases
```

3. Verify installation:
```bash
cd NeighborGov_contract
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Joining the Neighborhood

```clarity
;; Any user can join the neighborhood governance
(contract-call? .NeighborGov join-neighborhood)
```

### Creating a Proposal

```clarity
;; Create a funding proposal
(contract-call? .NeighborGov create-proposal
    "Park Bench Installation"
    "Proposal to install 3 benches in the community park area"
    "funding"
    u500000000  ;; 500 STX in microSTX
    (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
)

;; Create a general proposal
(contract-call? .NeighborGov create-proposal
    "Weekend Quiet Hours"
    "Establish quiet hours on weekends from 10pm to 8am"
    "policy"
    u0
    none
)
```

### Voting on Proposals

```clarity
;; Vote in favor of proposal #1
(contract-call? .NeighborGov cast-vote u1 true)

;; Vote against proposal #2
(contract-call? .NeighborGov cast-vote u2 false)
```

### Contributing to Treasury

```clarity
;; Contribute 10 STX to community treasury
(contract-call? .NeighborGov contribute-to-treasury u10000000)
```

### Delegating Voting Power

```clarity
;; Delegate votes to a trusted neighbor
(contract-call? .NeighborGov delegate-vote 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Later, revoke delegation
(contract-call? .NeighborGov revoke-delegation)
```

### Finalizing and Executing Proposals

```clarity
;; Finalize a proposal after voting period ends
(contract-call? .NeighborGov finalize-proposal u1)

;; Execute a passed funding proposal
(contract-call? .NeighborGov execute-funding-proposal u1)
```

## Contract Functions Documentation

### Public Functions

#### Membership

| Function | Parameters | Description |
|----------|------------|-------------|
| `join-neighborhood` | none | Register as a community member and receive governance tokens |
| `leave-neighborhood` | none | Exit the community, burn tokens, deactivate membership |

#### Proposals

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title`, `description`, `proposal-type`, `amount-requested`, `recipient` | Create a new community proposal |
| `finalize-proposal` | `proposal-id` | Close voting and determine outcome |
| `execute-funding-proposal` | `proposal-id` | Disburse approved funds to recipient |

#### Voting

| Function | Parameters | Description |
|----------|------------|-------------|
| `cast-vote` | `proposal-id`, `vote-for` | Cast a weighted vote on an active proposal |
| `delegate-vote` | `delegate` | Transfer voting power to another member |
| `revoke-delegation` | none | Reclaim delegated voting power |

#### Treasury

| Function | Parameters | Description |
|----------|------------|-------------|
| `contribute-to-treasury` | `amount` | Donate STX to the community treasury |

#### Admin

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-governance-paused` | `paused` | Emergency pause/unpause (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `proposal-id` | Proposal details or none |
| `get-member` | `member` | Member data or none |
| `get-vote` | `proposal-id`, `voter` | Vote record or none |
| `get-total-members` | none | Current member count |
| `get-treasury-balance` | none | Treasury balance in microSTX |
| `get-proposal-count` | none | Total proposals created |
| `is-member` | `address` | Boolean membership status |
| `get-voting-power` | `member` | Token balance |
| `is-governance-paused` | none | Pause status |
| `can-finalize-proposal` | `proposal-id` | Whether proposal can be finalized |
| `get-delegation` | `member` | Delegate address or none |
| `would-proposal-pass` | `proposal-id` | Current pass/fail projection |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-NOT-MEMBER | Caller is not an active member |
| u102 | ERR-ALREADY-MEMBER | Address already registered |
| u103 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u104 | ERR-PROPOSAL-EXPIRED | Proposal voting period ended |
| u105 | ERR-ALREADY-VOTED | Member already voted on proposal |
| u106 | ERR-INSUFFICIENT-FUNDS | Treasury lacks required funds |
| u107 | ERR-PROPOSAL-NOT-PASSED | Proposal did not achieve approval |
| u108 | ERR-ALREADY-EXECUTED | Proposal already executed |
| u109 | ERR-VOTING-ACTIVE | Cannot finalize during active voting |
| u110 | ERR-INVALID-AMOUNT | Invalid contribution amount |
| u111 | ERR-PROPOSAL-ACTIVE | Proposal is still active |

## Deployment Guide

### Local Development (Devnet)

```bash
cd NeighborGov_contract
clarinet integrate
```

This launches a local Stacks node with the contract deployed for testing.

### Testnet Deployment

1. Configure your wallet in `settings/Testnet.toml`:
```toml
[accounts.deployer]
mnemonic = "your twelve word seed phrase here"
```

2. Ensure you have testnet STX from the [Stacks Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet)

3. Deploy:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure production wallet in `settings/Mainnet.toml`:
```toml
[accounts.deployer]
mnemonic = "your secure mainnet seed phrase"
```

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply deployment:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Verification

```bash
# Verify contract deployment
stacks-cli get-contract-info <deployer-address>.NeighborGov --network mainnet

# Check contract source
stacks-cli call-read <deployer-address>.NeighborGov get-total-members --network mainnet
```

## Project Structure

```
NeighborGov/
├── README.md
└── NeighborGov_contract/
    ├── Clarinet.toml              # Project configuration
    ├── contracts/
    │   └── NeighborGov.clar       # Main smart contract
    ├── settings/
    │   ├── Devnet.toml            # Local development config
    │   ├── Testnet.toml           # Testnet deployment config
    │   └── Mainnet.toml           # Mainnet deployment config
    └── tests/                     # Contract test files
```

## Security Considerations

### Access Control
- Contract owner has emergency pause capability only
- All governance actions require active membership
- Proposal execution restricted to passed proposals

### Economic Security
- Token minting controlled by membership registration
- Treasury withdrawals require proposal approval
- Token burning on membership exit prevents accumulation attacks

### Voting Security
- One vote per member per proposal enforced on-chain
- Voting weight determined by token balance at vote time
- Quorum requirements prevent low-participation manipulation

### Known Limitations
- Delegation transfers full token balance (all-or-nothing)
- No proposal amendment mechanism after creation
- Contract owner cannot be transferred
- No time-lock on proposal execution

### Recommendations
- Conduct professional security audit before mainnet deployment
- Start with small treasury amounts during initial operation
- Consider implementing multi-sig for high-value proposals
- Monitor for unusual voting patterns

## Testing

### Run All Tests
```bash
cd NeighborGov_contract
clarinet test
```

### Run Specific Test File
```bash
clarinet test tests/neighbor-gov_test.ts
```

### Interactive Console
```bash
clarinet console
```

Example console session:
```clarity
>> (contract-call? .NeighborGov join-neighborhood)
(ok true)
>> (contract-call? .NeighborGov get-total-members)
u1
>> (contract-call? .NeighborGov get-voting-power tx-sender)
u100
```

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/new-feature`
3. Make changes and add tests
4. Ensure all tests pass: `clarinet test`
5. Submit a pull request

## License

MIT License - see LICENSE file for details.

## Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/language-overview)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Stacks Explorer](https://explorer.stacks.co/)
