# ArbitratorScore

Arbitrator reputation oracle tracking dispute resolution impartiality, precedent consistency, and party satisfaction across blockchain arbitration cases.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

ArbitratorScore is a Clarity smart contract designed for the Stacks blockchain that provides a decentralized reputation system for arbitrators in blockchain-based dispute resolution. The contract tracks three key metrics for each arbitrator:

1. **Impartiality Score** - Measures perceived fairness based on party feedback
2. **Precedent Consistency Score** - Tracks how consistently an arbitrator applies rulings across similar cases
3. **Party Satisfaction Score** - Captures overall satisfaction ratings from dispute parties

These metrics are combined into a weighted composite score that provides a comprehensive view of arbitrator performance.

## Features

### Arbitrator Management
- Register new arbitrators with neutral starting scores
- Activate and deactivate arbitrators as needed
- Track arbitrator registration timestamps and case history

### Case Management
- Create arbitration cases with designated parties and arbitrator
- Record case outcomes (party-a, party-b, split, dismissed)
- Link cases to precedents for consistency tracking
- Prevent self-assignment of arbitrators to their own disputes

### Reputation Scoring System
- **Rolling Average Calculations**: Scores update incrementally with each case
- **Weighted Composite Score**: Combines metrics with configurable weights
  - Impartiality: 40%
  - Precedent Consistency: 30%
  - Party Satisfaction: 30%
- **0-100 Scale**: All scores normalized to a consistent scale

### Party Ratings
- Allow dispute parties to rate arbitrators after case resolution
- One rating per party per case (prevents duplicate ratings)
- Captures both satisfaction and perceived impartiality

### Access Control
- Owner-based administration
- Authorized submitter system for oracle/validator integration
- Role-based function access

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Score Range | 0-100 |
| Default Starting Score | 50 (neutral) |

### Score Weights

| Metric | Weight |
|--------|--------|
| Impartiality | 40% |
| Precedent Consistency | 30% |
| Party Satisfaction | 30% |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ARBITRATOR-NOT-FOUND | Arbitrator does not exist |
| u102 | ERR-CASE-NOT-FOUND | Case ID does not exist |
| u103 | ERR-CASE-ALREADY-EXISTS | Case ID already in use |
| u104 | ERR-CASE-NOT-RESOLVED | Case must be resolved first |
| u105 | ERR-CASE-ALREADY-RESOLVED | Case has already been resolved |
| u106 | ERR-INVALID-SCORE | Score outside valid range (0-100) |
| u107 | ERR-INVALID-PARTY | Invalid party specified |
| u108 | ERR-ALREADY-RATED | Party has already rated this case |
| u109 | ERR-NOT-CASE-PARTY | Caller is not a party to the case |
| u110 | ERR-ARBITRATOR-EXISTS | Arbitrator already registered |
| u111 | ERR-SELF-ASSIGNMENT | Arbitrator cannot be assigned to own case |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- Node.js (v16 or higher)
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/ArbitratorScore.git
cd ArbitratorScore
```

2. Install dependencies:
```bash
cd ArbitratorScore_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Register an Arbitrator

```clarity
;; As contract owner or authorized submitter
(contract-call? .ArbitratorScore register-arbitrator 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Create an Arbitration Case

```clarity
;; Create a new case with case-id 1
(contract-call? .ArbitratorScore create-case
    u1
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; arbitrator
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE  ;; party-a
    'SP1H1733V5MZ3SZ9XRW9FKYGEZT0JDGEB8Y634C7R  ;; party-b
    "contract-dispute"                             ;; case-type
)
```

### Resolve a Case

```clarity
;; Resolve case with outcome
(contract-call? .ArbitratorScore resolve-case u1 "party-a")
```

### Submit Party Rating (as dispute party)

```clarity
;; Party rates the arbitrator after case resolution
(contract-call? .ArbitratorScore submit-party-rating
    u1     ;; case-id
    u85    ;; satisfaction score (0-100)
    u90    ;; perceived impartiality (0-100)
)
```

### Submit Precedent Score

```clarity
;; Link case to precedent and score consistency
(contract-call? .ArbitratorScore submit-precedent-score
    u2     ;; case-id
    u1     ;; precedent-case-id
    u80    ;; consistency score (0-100)
)
```

### Query Arbitrator Information

```clarity
;; Get full arbitrator profile
(contract-call? .ArbitratorScore get-arbitrator 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get composite score only
(contract-call? .ArbitratorScore get-arbitrator-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get detailed breakdown of all scores
(contract-call? .ArbitratorScore get-arbitrator-detailed-scores 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get arbitrator statistics (case counts, resolution rate)
(contract-call? .ArbitratorScore get-arbitrator-stats 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Contract Functions

### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `add-authorized-submitter` | `(submitter principal)` | Add an authorized oracle/validator address |
| `remove-authorized-submitter` | `(submitter principal)` | Remove an authorized submitter |

### Arbitrator Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-arbitrator` | `(arbitrator principal)` | Register a new arbitrator with neutral scores |
| `deactivate-arbitrator` | `(arbitrator principal)` | Deactivate an arbitrator |
| `reactivate-arbitrator` | `(arbitrator principal)` | Reactivate a previously deactivated arbitrator |

### Case Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-case` | `(case-id uint)` `(arbitrator principal)` `(party-a principal)` `(party-b principal)` `(case-type string-ascii)` | Create a new arbitration case |
| `resolve-case` | `(case-id uint)` `(outcome string-ascii)` | Mark a case as resolved with outcome |

### Scoring Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `submit-precedent-score` | `(case-id uint)` `(precedent-case-id uint)` `(consistency-score uint)` | Submit precedent consistency score |
| `submit-party-rating` | `(case-id uint)` `(satisfaction uint)` `(impartiality-perceived uint)` | Allow case party to rate arbitrator |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-arbitrator` | `(arbitrator principal)` | Full arbitrator profile |
| `get-arbitrator-score` | `(arbitrator principal)` | Composite score only |
| `get-arbitrator-detailed-scores` | `(arbitrator principal)` | All score components |
| `get-arbitrator-stats` | `(arbitrator principal)` | Case counts and resolution rate |
| `get-case` | `(case-id uint)` | Case details |
| `get-case-precedent` | `(case-id uint)` | Precedent linkage info |
| `get-party-rating` | `(case-id uint)` `(rater principal)` | Party's rating for case |
| `has-party-rated` | `(case-id uint)` `(party principal)` | Check if party has rated |
| `get-total-arbitrators` | none | Total registered arbitrators |
| `get-total-cases` | none | Total cases created |
| `is-submitter-authorized` | `(submitter principal)` | Check authorization status |
| `get-contract-owner` | none | Contract owner address |
| `is-arbitrator-active` | `(arbitrator principal)` | Check if arbitrator is active |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd ArbitratorScore_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet first

2. Configure `settings/Mainnet.toml` with production settings

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co)

### Post-Deployment Setup

1. Add authorized submitters for oracle integration:
```clarity
(contract-call? .ArbitratorScore add-authorized-submitter 'SP_ORACLE_ADDRESS)
```

2. Register initial arbitrators as needed

## Security Notes

### Access Control
- **Contract Owner**: The deploying address becomes the permanent contract owner with full administrative privileges
- **Authorized Submitters**: Secondary addresses that can register arbitrators, create cases, and submit scores
- Only case parties can submit satisfaction ratings for their cases

### Input Validation
- All scores are validated to be within the 0-100 range
- Arbitrators cannot be assigned to cases where they are a party
- Duplicate case IDs and arbitrator registrations are prevented
- Parties can only rate resolved cases once

### Considerations
- **Immutable Owner**: The contract owner cannot be changed after deployment
- **Score Manipulation**: While rolling averages provide resistance, early cases have outsized impact on scores
- **Oracle Trust**: The system relies on authorized submitters to provide accurate precedent consistency scores
- **No Deletion**: Cases and arbitrator records cannot be deleted, only deactivated

### Best Practices
- Carefully vet addresses before adding as authorized submitters
- Monitor arbitrator activity for unusual patterns
- Consider implementing additional governance mechanisms for high-stakes deployments
- Regularly audit authorized submitter list

## Data Structures

### Arbitrator Profile
```clarity
{
    registered-at: uint,           ;; Block height of registration
    total-cases: uint,             ;; Total assigned cases
    resolved-cases: uint,          ;; Completed cases
    impartiality-score: uint,      ;; 0-100
    precedent-score: uint,         ;; 0-100
    satisfaction-score: uint,      ;; 0-100
    composite-score: uint,         ;; Weighted average
    active: bool                   ;; Active status
}
```

### Case Record
```clarity
{
    arbitrator: principal,
    party-a: principal,
    party-b: principal,
    case-type: (string-ascii 64),
    created-at: uint,
    resolved-at: uint,
    outcome: (string-ascii 32),    ;; "party-a", "party-b", "split", "dismissed"
    is-resolved: bool
}
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

Built with Clarity for the Stacks Blockchain
