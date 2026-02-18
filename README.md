# HabitatChain

HabitatChain is a decentralized governance protocol built on the Stacks blockchain for managing protected area designation decisions. It combines stakeholder democracy with expert oracle validation to ensure that habitat protection proposals are both scientifically sound and community-supported before they are ratified on-chain.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Project Structure](#project-structure)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions Documentation](#contract-functions-documentation)
- [Deployment Guide](#deployment-guide)
- [Error Codes Reference](#error-codes-reference)
- [Security Notes](#security-notes)
- [License](#license)

---

## Overview

Protected area governance is often plagued by opaque decision-making, limited public participation, and insufficient scientific review. HabitatChain addresses these challenges by encoding the full governance lifecycle directly into a Clarity smart contract on the Stacks blockchain. Every proposal, expert review, vote, and final decision is recorded immutably on-chain, providing a transparent and auditable record of how conservation decisions are made.

The governance flow requires three distinct parties:

1. **Contract Owner** - Deploys the contract, registers trusted expert oracles, and activates proposals for review and voting.
2. **Expert Oracles** - Domain specialists (marine biologists, forestry experts, wetland ecologists, etc.) who conduct scientific validation of proposals before community voting begins.
3. **Stakeholders** - Registered community members, NGOs, and government representatives who cast weighted votes on oracle-validated proposals.

---

## Features

**Multi-Role Stakeholder Participation**
Stakeholders self-register under one of three roles: Community, NGO, or Government. Each role carries a different voting weight, reflecting the varying levels of formal accountability and expertise across participant types.

**Expert Oracle Validation Gate**
Proposals must receive a scientific approval from an assigned expert oracle before any stakeholder voting can occur. If an oracle rejects a proposal, it is immediately marked as rejected without proceeding to a vote. This prevents uninformed or ecologically harmful proposals from consuming governance bandwidth.

**Weighted Voting with Quorum and Majority Thresholds**
Votes are not simply counted head-to-head. Each vote carries the weight of the voter's role. Finalization requires both a quorum (30% of registered stakeholders must have voted) and a weighted supermajority (at least 51% of total cast weight must favor the proposal).

**Time-Bounded Voting Periods**
Each proposal has a fixed voting window of approximately 10 days (1,440 Stacks blocks). Votes cast after the window closes are rejected. Proposals that do not get finalized after the window may be expired.

**Cumulative Protected Area Tracking**
When a proposal passes, the designated area in hectares is added to a running on-chain total. This provides a live, tamper-proof record of how much land or water area has been formally designated as protected through the protocol.

**Oracle Performance Tracking**
Each oracle accumulates a validation count on-chain, providing a transparent record of their activity and contribution to the governance process.

**Fully Transparent Read-Only Queries**
All proposal data, stakeholder details, oracle records, individual votes, governance statistics, and voting parameters are queryable through read-only functions with no transaction required.

---

## Technical Specifications

| Property              | Value                                         |
|-----------------------|-----------------------------------------------|
| Blockchain            | Stacks                                        |
| Language              | Clarity 3                                     |
| Epoch                 | Latest                                        |
| Development Framework | Clarinet                                      |
| Test Framework        | Vitest with Clarinet JS SDK                   |
| Voting Period         | 1,440 blocks (~10 days at ~10 min/block)      |
| Quorum Threshold      | 30% of registered stakeholders must vote      |
| Pass Threshold        | 51% of total weighted votes must be in favor  |
| Stakeholder Roles     | Community (weight 1), NGO (weight 2), Government (weight 3) |

### Proposal Status State Machine

```
PENDING (0)
    |
    | activate-proposal (owner assigns oracle)
    v
ACTIVE (1)
    |
    |-- submit-oracle-validation (approved=true)  --> VALIDATED (2)
    |                                                      |
    |                                                      | cast-vote + finalize-proposal
    |                                                      |
    |                                                      |-- quorum met, majority >= 51% --> PASSED (3)
    |                                                      |-- quorum not met or majority < 51% --> REJECTED (4)
    |
    |-- submit-oracle-validation (approved=false) --> REJECTED (4)
    |
    |-- voting window expires without finalization --> EXPIRED (5)
```

---

## Project Structure

```
HabitatChain/
├── README.md
└── HabitatChain_contract/
    ├── Clarinet.toml                    # Clarinet project configuration
    ├── package.json                     # Node.js dependencies for testing
    ├── tsconfig.json                    # TypeScript configuration
    ├── vitest.config.js                 # Vitest configuration
    ├── contracts/
    │   └── HabitatChain.clar            # Main governance smart contract
    ├── settings/
    │   ├── Devnet.toml                  # Local development network settings
    │   ├── Testnet.toml                 # Stacks testnet settings
    │   └── Mainnet.toml                 # Stacks mainnet settings
    └── tests/
        └── HabitatChain.test.ts         # Integration tests
```

---

## Installation

### Prerequisites

- [Node.js](https://nodejs.org/) v18 or later
- [Clarinet](https://github.com/hirosystems/clarinet) v2 or later

Install Clarinet via Homebrew (macOS/Linux):

```bash
brew install clarinet
```

Or via the installer script:

```bash
curl -sL https://get.hiro.so/clarinet | sh
```

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/HabitatChain.git
cd HabitatChain/HabitatChain_contract
```

2. Install Node.js dependencies for the test suite:

```bash
npm install
```

3. Verify the Clarinet project configuration:

```bash
clarinet check
```

A successful check confirms that the contract compiles without errors.

4. Run the test suite:

```bash
npm test
```

---

## Usage Examples

The examples below use Clarinet console syntax. Launch the console with:

```bash
clarinet console
```

### Step 1: Register an Expert Oracle (Contract Owner Only)

```clarity
(contract-call? .HabitatChain register-oracle
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  "Dr. Elena Vasquez"
  "wetland")
```

Returns: `(ok u1)` — the assigned oracle ID.

### Step 2: Register as a Stakeholder

```clarity
;; Community member (role u1)
(contract-call? .HabitatChain register-stakeholder u1)

;; NGO representative (role u2)
(contract-call? .HabitatChain register-stakeholder u2)

;; Government official (role u3)
(contract-call? .HabitatChain register-stakeholder u3)
```

Returns: `(ok true)` on success.

### Step 3: Submit a Protected Area Proposal

```clarity
(contract-call? .HabitatChain submit-proposal
  "Okafor Wetlands Reserve"
  "Niger Delta, Nigeria — coordinates 5.0N 6.1E"
  u14500
  "Critical freshwater wetland supporting migratory bird species and local fishing communities.")
```

Returns: `(ok u1)` — the assigned proposal ID.

### Step 4: Activate the Proposal (Contract Owner Only)

The owner assigns an oracle to review the proposal, transitioning it from PENDING to ACTIVE:

```clarity
(contract-call? .HabitatChain activate-proposal u1 u1)
```

Returns: `(ok true)`.

### Step 5: Oracle Submits Validation

Called by the assigned oracle's address:

```clarity
(contract-call? .HabitatChain submit-oracle-validation
  u1
  true
  "Site assessment confirms presence of IUCN Red List species and intact hydrological connectivity. Designation recommended.")
```

Returns: `(ok true)` if approved, `(ok false)` if rejected.

### Step 6: Stakeholders Cast Votes

After oracle approval, registered stakeholders may vote during the active window:

```clarity
;; Vote in favor
(contract-call? .HabitatChain cast-vote u1 true)

;; Vote against
(contract-call? .HabitatChain cast-vote u1 false)
```

Returns: `(ok <weight>)` — the voter's weight applied to the tally.

### Step 7: Finalize the Proposal

After the voting window closes, anyone may call finalization:

```clarity
(contract-call? .HabitatChain finalize-proposal u1)
```

Returns: `(ok u3)` if passed, `(ok u4)` if rejected.

### Querying Contract State

```clarity
;; Get full proposal details
(contract-call? .HabitatChain get-proposal u1)

;; Get live voting status for a proposal
(contract-call? .HabitatChain get-proposal-voting-status u1)

;; Get governance-wide statistics
(contract-call? .HabitatChain get-governance-stats)

;; Get voting parameters
(contract-call? .HabitatChain get-voting-parameters)

;; Look up a stakeholder record
(contract-call? .HabitatChain get-stakeholder 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Look up an oracle by ID
(contract-call? .HabitatChain get-oracle u1)

;; Look up an oracle by address
(contract-call? .HabitatChain get-oracle-by-address 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)

;; Check a specific vote
(contract-call? .HabitatChain get-vote u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check registration status
(contract-call? .HabitatChain is-registered-stakeholder 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
(contract-call? .HabitatChain is-registered-oracle 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

---

## Contract Functions Documentation

### Oracle Management (Owner Only)

#### `register-oracle`

Registers a new expert oracle. Only callable by the contract owner.

| Parameter   | Type               | Description                                    |
|-------------|--------------------|------------------------------------------------|
| `address`   | `principal`        | Stacks address of the oracle                   |
| `name`      | `string-ascii 64`  | Human-readable name of the oracle              |
| `specialty`  | `string-ascii 64`  | Domain of expertise (e.g., "marine", "forest") |

Returns: `(ok uint)` — the new oracle ID, or an error code.

Errors: `ERR-NOT-AUTHORIZED` (u100), `ERR-ALREADY-REGISTERED` (u101), `ERR-INVALID-PARAM` (u113)

---

#### `deactivate-oracle`

Deactivates an oracle, preventing them from being assigned to future proposals. Only callable by the contract owner. Does not affect existing oracle assignments.

| Parameter   | Type   | Description       |
|-------------|--------|-------------------|
| `oracle-id` | `uint` | ID of the oracle  |

Returns: `(ok true)` or an error code.

Errors: `ERR-NOT-AUTHORIZED` (u100), `ERR-ORACLE-NOT-FOUND` (u108)

---

### Stakeholder Management

#### `register-stakeholder`

Allows a principal to self-register as a stakeholder. Each address may only register once.

| Parameter | Type   | Description                                          |
|-----------|--------|------------------------------------------------------|
| `role`    | `uint` | `u1` = Community, `u2` = NGO, `u3` = Government     |

Voting weights assigned by role:
- Community (`u1`): weight 1
- NGO (`u2`): weight 2
- Government (`u3`): weight 3

Returns: `(ok true)` or an error code.

Errors: `ERR-ALREADY-REGISTERED` (u101), `ERR-INVALID-PARAM` (u113)

---

### Proposal Lifecycle

#### `submit-proposal`

Submits a new protected area designation proposal. The caller must be a registered stakeholder. The proposal is created in PENDING status and is not immediately open for voting.

| Parameter        | Type                | Description                                   |
|------------------|---------------------|-----------------------------------------------|
| `title`          | `string-ascii 128`  | Short title of the proposed area              |
| `location`       | `string-ascii 128`  | Geographic location description               |
| `area-hectares`  | `uint`              | Size of the proposed protected area           |
| `description`    | `string-ascii 256`  | Detailed description of the proposal          |

Returns: `(ok uint)` — the new proposal ID, or an error code.

Errors: `ERR-NOT-REGISTERED` (u102), `ERR-INVALID-PARAM` (u113)

---

#### `activate-proposal`

Transitions a proposal from PENDING to ACTIVE and assigns a specific oracle to validate it. Only callable by the contract owner. The oracle must be registered and active.

| Parameter     | Type   | Description                                    |
|---------------|--------|------------------------------------------------|
| `proposal-id` | `uint` | ID of the proposal to activate                 |
| `oracle-id`   | `uint` | ID of the oracle to assign for validation      |

Returns: `(ok true)` or an error code.

Errors: `ERR-NOT-AUTHORIZED` (u100), `ERR-PROPOSAL-NOT-FOUND` (u103), `ERR-PROPOSAL-ACTIVE` (u105), `ERR-ORACLE-NOT-FOUND` (u108)

---

### Oracle Validation

#### `submit-oracle-validation`

The assigned oracle submits their scientific assessment of the proposal. If approved, the proposal status advances to VALIDATED and stakeholders may vote. If rejected, the proposal is immediately finalized as REJECTED.

This function is callable only by the oracle address that was assigned to the specific proposal via `activate-proposal`.

| Parameter     | Type                | Description                                     |
|---------------|---------------------|-------------------------------------------------|
| `proposal-id` | `uint`              | ID of the proposal being validated              |
| `approved`    | `bool`              | `true` to approve, `false` to reject            |
| `notes`       | `string-ascii 256`  | Scientific notes or reasoning for the decision  |

Returns: `(ok bool)` — mirrors the `approved` value, or an error code.

Errors: `ERR-NOT-AUTHORIZED` (u100), `ERR-ORACLE-NOT-FOUND` (u108), `ERR-ORACLE-ALREADY-SET` (u109), `ERR-PROPOSAL-NOT-FOUND` (u103)

---

### Stakeholder Voting

#### `cast-vote`

Casts a weighted vote on a proposal. The proposal must be in VALIDATED status (oracle-approved) and within its active voting window. Each stakeholder may vote only once per proposal.

| Parameter     | Type   | Description                            |
|---------------|--------|----------------------------------------|
| `proposal-id` | `uint` | ID of the proposal to vote on          |
| `vote-for`    | `bool` | `true` to vote in favor, `false` against |

Returns: `(ok uint)` — the voter's weight applied, or an error code.

Errors: `ERR-NOT-REGISTERED` (u102), `ERR-PROPOSAL-NOT-FOUND` (u103), `ERR-PROPOSAL-EXPIRED` (u104), `ERR-ALREADY-VOTED` (u106), `ERR-NOT-VALIDATED` (u110)

---

### Finalization

#### `finalize-proposal`

Closes the voting period and determines the final outcome. May be called by any principal once the voting window has elapsed. The function:

1. Checks that quorum was reached (total voters >= 30% of registered stakeholders).
2. Checks that the weighted majority threshold was met (weight-for >= 51% of total cast weight).
3. Sets the final status to PASSED or REJECTED accordingly.
4. If PASSED, adds the proposal's `area-hectares` to the global `total-area-protected` counter.

| Parameter     | Type   | Description                              |
|---------------|--------|------------------------------------------|
| `proposal-id` | `uint` | ID of the proposal to finalize           |

Returns: `(ok uint)` — the final status code (`u3` = PASSED, `u4` = REJECTED), or an error code.

Errors: `ERR-PROPOSAL-NOT-FOUND` (u103), `ERR-PROPOSAL-ACTIVE` (u105), `ERR-ALREADY-FINALIZED` (u111)

---

### Read-Only Functions

#### `get-proposal`

Returns the full data map entry for a proposal, or `none` if it does not exist.

```clarity
(get-proposal (proposal-id uint)) => (optional { ... })
```

#### `get-proposal-voting-status`

Returns a summary view of the current voting state including vote counts, weighted totals, blocks remaining in the voting window, oracle approval status, and current status code.

```clarity
(get-proposal-voting-status (proposal-id uint)) => (optional { ... })
```

#### `get-stakeholder`

Returns the registration record for a stakeholder address.

```clarity
(get-stakeholder (address principal)) => (optional { role, weight, registered-at, proposals-voted })
```

#### `get-oracle`

Returns the oracle record for a given oracle ID.

```clarity
(get-oracle (oracle-id uint)) => (optional { address, name, specialty, active, validations })
```

#### `get-oracle-by-address`

Resolves a principal address to the full oracle record.

```clarity
(get-oracle-by-address (address principal)) => (optional { ... })
```

#### `get-vote`

Returns the vote record for a specific voter on a specific proposal.

```clarity
(get-vote (proposal-id uint) (voter principal)) => (optional { vote, weight, block })
```

#### `get-governance-stats`

Returns protocol-wide counters: total proposals, total oracles, total stakeholders, and total hectares protected.

```clarity
(get-governance-stats) => { total-proposals, total-oracles, total-stakeholders, total-area-protected }
```

#### `get-voting-parameters`

Returns the immutable governance parameters compiled into the contract.

```clarity
(get-voting-parameters) => { voting-period: u1440, quorum-threshold: u30, pass-threshold: u51 }
```

#### `is-registered-stakeholder`

Returns `true` if the given principal is a registered stakeholder.

```clarity
(is-registered-stakeholder (address principal)) => bool
```

#### `is-registered-oracle`

Returns `true` if the given principal is a registered oracle.

```clarity
(is-registered-oracle (address principal)) => bool
```

---

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet devnet:

```bash
cd HabitatChain_contract
clarinet devnet start
```

2. The contract will be automatically deployed to the devnet using the accounts defined in `settings/Devnet.toml`.

3. Open the Clarinet console in a second terminal to interact with the deployed contract:

```bash
clarinet console
```

### Testnet Deployment

1. Configure your deployer account in `settings/Testnet.toml`. Ensure the account has sufficient STX for transaction fees.

2. Deploy using Clarinet:

```bash
clarinet deployments apply --testnet
```

3. Verify the deployment by checking the contract address on the [Hiro Explorer (Testnet)](https://explorer.hiro.so/?chain=testnet).

### Mainnet Deployment

> Mainnet deployment is irreversible. Review all contract logic and parameters thoroughly before proceeding.

1. Ensure your deployer wallet in `settings/Mainnet.toml` holds sufficient STX.

2. Run a final check on the contract:

```bash
clarinet check
```

3. Deploy to mainnet:

```bash
clarinet deployments apply --mainnet
```

4. Record the deployed contract address. The deployer address becomes the immutable `CONTRACT-OWNER` — this cannot be changed after deployment.

5. Verify the deployment on the [Hiro Explorer (Mainnet)](https://explorer.hiro.so/).

### Post-Deployment Initialization

After deploying, perform these steps using the owner account:

1. Register all initial expert oracles via `register-oracle`.
2. Communicate the contract address to prospective stakeholders so they can self-register.
3. Establish an off-chain process for stakeholders to submit proposals and for the owner to review and activate them.

---

## Error Codes Reference

| Code | Constant               | Description                                                      |
|------|------------------------|------------------------------------------------------------------|
| u100 | ERR-NOT-AUTHORIZED     | Caller does not have permission to perform this action           |
| u101 | ERR-ALREADY-REGISTERED | Address is already registered as a stakeholder or oracle         |
| u102 | ERR-NOT-REGISTERED     | Caller is not a registered stakeholder                           |
| u103 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist or is in an unexpected state          |
| u104 | ERR-PROPOSAL-EXPIRED   | Voting window has closed; votes are no longer accepted           |
| u105 | ERR-PROPOSAL-ACTIVE    | Proposal is still active; operation requires it to be concluded  |
| u106 | ERR-ALREADY-VOTED      | The caller has already cast a vote on this proposal              |
| u107 | ERR-INVALID-VOTE       | Vote value is not valid                                          |
| u108 | ERR-ORACLE-NOT-FOUND   | Oracle ID does not exist                                         |
| u109 | ERR-ORACLE-ALREADY-SET | Oracle validation has already been submitted for this proposal   |
| u110 | ERR-NOT-VALIDATED      | Proposal has not yet received oracle approval                    |
| u111 | ERR-ALREADY-FINALIZED  | Proposal has already been finalized                              |
| u112 | ERR-QUORUM-NOT-MET     | Insufficient participation to reach quorum                       |
| u113 | ERR-INVALID-PARAM      | A function parameter failed validation                           |
| u114 | ERR-ORACLE-REJECTED    | Oracle rejected the proposal; it cannot proceed to voting        |

---

## Security Notes

**Immutable Contract Owner**
The `CONTRACT-OWNER` is set to `tx-sender` at deployment time and is stored as a constant. There is no mechanism to transfer ownership. The deploying account retains permanent administrative control over oracle registration, oracle deactivation, and proposal activation. Guard the deployer private key with corresponding care.

**No Oracle Reassignment**
Once a proposal is activated and an oracle is assigned, the oracle assignment cannot be changed. If an oracle becomes compromised or unavailable after assignment, the proposal may be stalled. Careful oracle selection before activation is essential.

**No Stakeholder Role Updates**
Stakeholder roles and weights are fixed at registration and cannot be updated. A stakeholder cannot re-register under a different role. Any role management must be handled through off-chain processes.

**No Vote Reversal**
Votes are final once cast. There is no mechanism to change or retract a vote. Stakeholders should verify the proposal details and oracle notes carefully before voting.

**Voting Period is Block-Based**
The voting period is measured in Stacks blocks, not wall-clock time. Block times on Stacks are approximately 10 minutes on average but can vary. The effective duration of a voting period may fluctuate in practice.

**Quorum Denominator Uses Total Registered Stakeholders**
The quorum calculation divides total votes cast by the total number of registered stakeholders at the time of finalization. If many stakeholders register after a proposal is submitted but do not vote, the quorum bar rises, which may cause proposals to fail due to apparent low participation even when active participation was reasonable at submission time.

**No Reentrancy Risk**
Clarity is a non-Turing-complete, interpreted language that does not support dynamic dispatch or recursive call cycles in the conventional sense. Standard Clarity reentrancy attack vectors are not applicable to this contract.

**Data Validation**
All public functions that accept string inputs assert non-zero length. Numeric inputs for area and role are validated against expected ranges. These guards reduce the risk of malformed on-chain state but do not constitute a comprehensive input sanitization layer; off-chain interfaces should perform additional validation before submitting transactions.

**Audit Recommendation**
Before mainnet deployment on a production conservation governance platform, a formal security audit by a Clarity-specialized firm is strongly recommended. Particular attention should be given to the quorum arithmetic and weighted vote tallying logic.

---

## License

This project is open source. See the repository for license details.
