# Construction Compliance Management Contract

## Overview

A blockchain-based platform for transparent construction project oversight, enabling certified inspectors to conduct verifiable inspections, track violations, manage compliance status, and maintain regulatory accountability through automated scoring and stake-based incentive mechanisms.

## Features

- Project registration and lifecycle management
- Inspector certification with stake-based accountability
- Verifiable inspection recording with cryptographic hashes
- Violation reporting and resolution tracking
- Automated compliance scoring
- Role-based access control with delegated management
- Reputation system for inspectors

## Contract Architecture

### Core Data Structures

**Projects**
- Owner and authorization management
- Status tracking (pending, active, completed, suspended, cancelled)
- Compliance status monitoring
- Inspection metrics and scoring
- Location and completion date tracking

**Inspectors**
- Credential storage (name, license, specialization)
- Stake requirements for accountability
- Performance metrics and reputation scores
- Active status management

**Inspections**
- Project association
- Inspector attribution
- Result classification (passed, failed, conditional)
- Verification hash for cryptographic proof
- Detailed notes and timestamps

**Violations**
- Severity levels (minor, moderate, major, critical)
- Category classification
- Resolution status tracking
- Automatic project status updates based on severity

## Status Codes

### Project Status
- `STATUS-PENDING-APPROVAL` (0): Awaiting approval
- `STATUS-ACTIVE` (1): Currently active
- `STATUS-COMPLETED` (2): Successfully completed
- `STATUS-SUSPENDED` (3): Temporarily suspended
- `STATUS-CANCELLED` (4): Cancelled

### Compliance Status
- `COMPLIANCE-UNDER-REVIEW` (0): Initial review state
- `COMPLIANCE-APPROVED` (1): Meets requirements
- `COMPLIANCE-REJECTED` (2): Failed compliance
- `COMPLIANCE-NEEDS-CORRECTION` (3): Requires remediation

### Inspection Results
- `RESULT-PENDING` (0): Awaiting completion
- `RESULT-PASSED` (1): Passed inspection
- `RESULT-FAILED` (2): Failed inspection
- `RESULT-CONDITIONAL` (3): Passed with conditions

### Violation Severity
- `SEVERITY-MINOR` (1): Low impact
- `SEVERITY-MODERATE` (2): Moderate impact
- `SEVERITY-MAJOR` (3): High impact, triggers suspension
- `SEVERITY-CRITICAL` (4): Critical impact, triggers suspension

### Violation Status
- `VIOLATION-OPEN` (0): Unresolved
- `VIOLATION-RESOLVED` (1): Resolved
- `VIOLATION-DISPUTED` (2): Under dispute

## Public Functions

### Project Management

**create-project**
```clarity
(create-project (name (string-ascii 100)) 
                (description (string-ascii 500)) 
                (location (string-ascii 200)) 
                (completion-date uint))
```
Creates a new construction project with specified details. Returns the new project ID.

**update-project-status**
```clarity
(update-project-status (project-id uint) (new-status uint))
```
Updates project status. Only callable by project owner or authorized managers.

**authorize-manager**
```clarity
(authorize-manager (project-id uint) (manager principal))
```
Grants management permissions to an additional user. Only callable by project owner.

**revoke-authorization**
```clarity
(revoke-authorization (project-id uint) (manager principal))
```
Removes management permissions. Only callable by project owner.

### Inspector Operations

**register-inspector**
```clarity
(register-inspector (name (string-ascii 50)) 
                    (license-number (string-ascii 50)) 
                    (specialization (string-ascii 100)))
```
Registers a new inspector with required stake deposit. Stakes tokens as collateral.

**submit-inspection**
```clarity
(submit-inspection (project-id uint) 
                   (inspection-type (string-ascii 50)) 
                   (result uint) 
                   (notes (string-ascii 500))
                   (verification-hash (buff 32)))
```
Records an inspection result with verification hash. Only callable by active, staked inspectors on active projects.

**report-violation**
```clarity
(report-violation (project-id uint) 
                  (category (string-ascii 100)) 
                  (severity uint) 
                  (description (string-ascii 500)))
```
Reports a compliance violation. Major and critical violations automatically suspend projects.

**resolve-violation**
```clarity
(resolve-violation (violation-id uint))
```
Marks a violation as resolved. Only callable by project managers.

### Administrative Functions

**deactivate-inspector**
```clarity
(deactivate-inspector (inspector-address principal))
```
Deactivates an inspector and returns their stake. Only callable by contract owner.

**set-stake-requirement**
```clarity
(set-stake-requirement (new-amount uint))
```
Updates the minimum stake requirement for inspectors. Only callable by contract owner.

## Read-Only Functions

**get-project**
```clarity
(get-project (project-id uint))
```
Returns complete project details.

**get-inspector**
```clarity
(get-inspector (inspector-address principal))
```
Returns inspector profile information.

**get-inspection**
```clarity
(get-inspection (inspection-id uint))
```
Returns specific inspection record.

**get-violation**
```clarity
(get-violation (violation-id uint))
```
Returns violation details.

**get-compliance-score**
```clarity
(get-compliance-score (project-id uint))
```
Calculates and returns project compliance score as a percentage (0-100).

**is-project-manager**
```clarity
(is-project-manager (project-id uint) (user principal))
```
Checks if a user has management authority for a project.

**is-inspector-valid**
```clarity
(is-inspector-valid (inspector-address principal))
```
Validates inspector certification, active status, and sufficient stake.

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS` (100): Insufficient permissions
- `ERR-PROJECT-NOT-FOUND` (101): Project does not exist
- `ERR-INSPECTOR-NOT-FOUND` (102): Inspector not registered
- `ERR-INVALID-STATUS` (103): Invalid status code
- `ERR-ALREADY-EXISTS` (104): Entity already registered
- `ERR-INVALID-PARAMETERS` (105): Invalid input parameters
- `ERR-INSUFFICIENT-STAKE` (106): Insufficient staked tokens
- `ERR-PROJECT-NOT-ACTIVE` (107): Project not in active state
- `ERR-VIOLATION-NOT-FOUND` (108): Violation record not found

## Usage Examples

### Registering as an Inspector

```clarity
(contract-call? .construction-compliance register-inspector 
  "John Smith" 
  "LIC-12345" 
  "Structural Engineering")
```

### Creating a Project

```clarity
(contract-call? .construction-compliance create-project 
  "Downtown Office Complex" 
  "12-story commercial building with underground parking" 
  "123 Main Street, City, State" 
  u1000000)
```

### Submitting an Inspection

```clarity
(contract-call? .construction-compliance submit-inspection 
  u1 
  "Foundation Inspection" 
  u1 
  "Foundation meets all structural requirements" 
  0x1234567890abcdef1234567890abcdef12345678)
```

### Reporting a Violation

```clarity
(contract-call? .construction-compliance report-violation 
  u1 
  "Safety Violation" 
  u3 
  "Missing safety railings on scaffolding")
```

## Security Considerations

1. **Stake-Based Accountability**: Inspectors must stake tokens to participate, creating financial incentive for honest reporting.

2. **Access Control**: Multiple layers of authorization ensure only appropriate parties can modify records.

3. **Immutable Records**: All inspections and violations are permanently recorded on-chain.

4. **Verification Hashes**: Cryptographic hashes provide tamper-evident proof of inspection authenticity.

5. **Automatic Enforcement**: Critical violations automatically trigger project suspension.

## Compliance Scoring

The compliance score is calculated as:

```
Compliance Score = (Passed Inspections / Total Inspections) * 100
```