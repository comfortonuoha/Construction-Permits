;; Construction Compliance Management Contract
;; A blockchain-based platform for transparent construction project oversight, enabling certified inspectors 
;; to conduct verifiable inspections, track violations, manage compliance status, and maintain regulatory 
;; accountability through automated scoring and stake-based incentive mechanisms

;; Contract administrator designated at deployment
(define-constant contract-owner tx-sender)

;; Error codes for access control and validation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-INSPECTOR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-INSUFFICIENT-STAKE (err u106))
(define-constant ERR-PROJECT-NOT-ACTIVE (err u107))
(define-constant ERR-VIOLATION-NOT-FOUND (err u108))

;; Global counters for tracking system-wide metrics
(define-data-var project-counter uint u0)
(define-data-var inspection-counter uint u0)
(define-data-var violation-counter uint u0)
(define-data-var inspector-stake-requirement uint u1000000)

;; Project lifecycle states
(define-constant STATUS-PENDING-APPROVAL u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-SUSPENDED u3)
(define-constant STATUS-CANCELLED u4)

;; Compliance approval states
(define-constant COMPLIANCE-UNDER-REVIEW u0)
(define-constant COMPLIANCE-APPROVED u1)
(define-constant COMPLIANCE-REJECTED u2)
(define-constant COMPLIANCE-NEEDS-CORRECTION u3)

;; Inspection outcome classifications
(define-constant RESULT-PENDING u0)
(define-constant RESULT-PASSED u1)
(define-constant RESULT-FAILED u2)
(define-constant RESULT-CONDITIONAL u3)

;; Violation severity levels
(define-constant SEVERITY-MINOR u1)
(define-constant SEVERITY-MODERATE u2)
(define-constant SEVERITY-MAJOR u3)
(define-constant SEVERITY-CRITICAL u4)

;; Violation resolution tracking states
(define-constant VIOLATION-OPEN u0)
(define-constant VIOLATION-RESOLVED u1)
(define-constant VIOLATION-DISPUTED u2)

;; Primary data map storing all registered construction projects
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 200),
    status: uint,
    compliance-status: uint,
    registered-at: uint,
    updated-at: uint,
    completion-date: uint,
    inspection-count: uint,
    passed-inspection-count: uint
  }
)

;; Registry of certified inspectors with credentials and performance metrics
(define-map inspectors
  { inspector-address: principal }
  {
    name: (string-ascii 50),
    license-number: (string-ascii 50),
    specialization: (string-ascii 100),
    is-active: bool,
    stake-amount: uint,
    total-inspections: uint,
    reputation-score: uint,
    registered-at: uint
  }
)

;; Financial stakes held by inspectors for accountability
(define-map inspector-stakes
  { inspector-address: principal }
  { staked-tokens: uint }
)

;; Comprehensive records of all conducted inspections
(define-map inspections
  { inspection-id: uint }
  {
    project-id: uint,
    inspector: principal,
    inspection-type: (string-ascii 50),
    result: uint,
    notes: (string-ascii 500),
    timestamp: uint,
    verification-hash: (buff 32)
  }
)

;; Violation records with severity and resolution tracking
(define-map violations
  { violation-id: uint }
  {
    project-id: uint,
    reporter: principal,
    category: (string-ascii 100),
    severity: uint,
    description: (string-ascii 500),
    status: uint,
    reported-at: uint,
    resolved-at: (optional uint)
  }
)

;; Authorization mapping for delegated project management
(define-map project-authorizations
  { project-id: uint, manager: principal }
  { authorized: bool }
)

;; Retrieves full project details by identifier
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Retrieves inspector profile information
(define-read-only (get-inspector (inspector-address principal))
  (map-get? inspectors { inspector-address: inspector-address })
)

;; Retrieves specific inspection record
(define-read-only (get-inspection (inspection-id uint))
  (map-get? inspections { inspection-id: inspection-id })
)

;; Retrieves violation details by identifier
(define-read-only (get-violation (violation-id uint))
  (map-get? violations { violation-id: violation-id })
)

;; Returns total number of registered projects
(define-read-only (get-project-count)
  (var-get project-counter)
)

;; Returns total number of completed inspections
(define-read-only (get-inspection-count)
  (var-get inspection-counter)
)

;; Returns total number of reported violations
(define-read-only (get-violation-count)
  (var-get violation-counter)
)

;; Verifies if user has management authority for project
(define-read-only (is-project-manager (project-id uint) (user principal))
  (let ((project-data (unwrap! (get-project project-id) false)))
    (or 
      (is-eq (get owner project-data) user)
      (default-to false (get authorized (map-get? project-authorizations { project-id: project-id, manager: user })))
    )
  )
)

;; Validates inspector certification and active status with sufficient stake
(define-read-only (is-inspector-valid (inspector-address principal))
  (match (get-inspector inspector-address)
    inspector-data (and 
      (get is-active inspector-data)
      (>= (get staked-tokens (default-to { staked-tokens: u0 } (map-get? inspector-stakes { inspector-address: inspector-address }))) (var-get inspector-stake-requirement))
    )
    false
  )
)

;; Calculates project compliance score as percentage of passed inspections
(define-read-only (get-compliance-score (project-id uint))
  (match (get-project project-id)
    project-data 
      (let ((total (get inspection-count project-data))
            (passed (get passed-inspection-count project-data)))
        (if (is-eq total u0)
          u0
          (/ (* passed u100) total)
        )
      )
    u0
  )
)

;; Validates string length is within acceptable range
(define-private (is-valid-string (text (string-ascii 500)))
  (and (> (len text) u0) (<= (len text) u500))
)

;; Checks if project exists in registry
(define-private (project-exists (project-id uint))
  (is-some (get-project project-id))
)

;; Checks if inspector exists in registry
(define-private (inspector-exists (inspector-address principal))
  (is-some (get-inspector inspector-address))
)

;; Checks if violation exists in records
(define-private (violation-exists (violation-id uint))
  (is-some (get-violation violation-id))
)

;; Creates new construction project with validation and initial status
(define-public (create-project (name (string-ascii 100)) (description (string-ascii 500)) (location (string-ascii 200)) (completion-date uint))
  (let ((new-id (+ (var-get project-counter) u1))
        (validated-name (if (and (> (len name) u0) (<= (len name) u100)) name ""))
        (validated-description (if (and (>= (len description) u0) (<= (len description) u500)) description ""))
        (validated-location (if (and (> (len location) u0) (<= (len location) u200)) location "")))
    (begin
      (asserts! (> (len validated-name) u0) ERR-INVALID-PARAMETERS)
      (asserts! (> (len validated-location) u0) ERR-INVALID-PARAMETERS)
      (asserts! (> completion-date block-height) ERR-INVALID-PARAMETERS)
      
      (map-set projects
        { project-id: new-id }
        {
          owner: tx-sender,
          name: validated-name,
          description: validated-description,
          location: validated-location,
          status: STATUS-PENDING-APPROVAL,
          compliance-status: COMPLIANCE-UNDER-REVIEW,
          registered-at: block-height,
          updated-at: block-height,
          completion-date: completion-date,
          inspection-count: u0,
          passed-inspection-count: u0
        }
      )
      
      (var-set project-counter new-id)
      (ok new-id)
    )
  )
)

;; Registers new inspector with credentials and required stake deposit
(define-public (register-inspector (name (string-ascii 50)) (license-number (string-ascii 50)) (specialization (string-ascii 100)))
  (let ((stake-required (var-get inspector-stake-requirement))
        (validated-name (if (and (> (len name) u0) (<= (len name) u50)) name ""))
        (validated-license (if (and (> (len license-number) u0) (<= (len license-number) u50)) license-number ""))
        (validated-spec (if (and (>= (len specialization) u0) (<= (len specialization) u100)) specialization "")))
    (begin
      (asserts! (> (len validated-name) u0) ERR-INVALID-PARAMETERS)
      (asserts! (> (len validated-license) u0) ERR-INVALID-PARAMETERS)
      (asserts! (is-none (get-inspector tx-sender)) ERR-ALREADY-EXISTS)
      
      (try! (stx-transfer? stake-required tx-sender (as-contract tx-sender)))
      
      (map-set inspectors
        { inspector-address: tx-sender }
        {
          name: validated-name,
          license-number: validated-license,
          specialization: validated-spec,
          is-active: true,
          stake-amount: stake-required,
          total-inspections: u0,
          reputation-score: u100,
          registered-at: block-height
        }
      )
      
      (map-set inspector-stakes
        { inspector-address: tx-sender }
        { staked-tokens: stake-required }
      )
      
      (ok true)
    )
  )
)

;; Updates project status with authorization verification
(define-public (update-project-status (project-id uint) (new-status uint))
  (let ((project-data (unwrap! (get-project project-id) ERR-PROJECT-NOT-FOUND)))
    (begin
      (asserts! (project-exists project-id) ERR-PROJECT-NOT-FOUND)
      (asserts! (is-project-manager project-id tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (<= new-status STATUS-CANCELLED) ERR-INVALID-STATUS)
      
      (map-set projects
        { project-id: project-id }
        (merge project-data { 
          status: new-status, 
          updated-at: block-height 
        })
      )
      
      (ok true)
    )
  )
)

;; Records inspection results with verification hash and updates project metrics
(define-public (submit-inspection 
                 (project-id uint) 
                 (inspection-type (string-ascii 50)) 
                 (result uint) 
                 (notes (string-ascii 500))
                 (verification-hash (buff 32)))
  (let ((project-data (unwrap! (get-project project-id) ERR-PROJECT-NOT-FOUND))
        (new-id (+ (var-get inspection-counter) u1))
        (validated-type (if (and (> (len inspection-type) u0) (<= (len inspection-type) u50)) inspection-type ""))
        (validated-notes (if (and (>= (len notes) u0) (<= (len notes) u500)) notes ""))
        (validated-hash (if (is-eq (len verification-hash) u32) verification-hash 0x00000000000000000000000000000000)))
    (begin
      (asserts! (project-exists project-id) ERR-PROJECT-NOT-FOUND)
      (asserts! (is-inspector-valid tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get status project-data) STATUS-ACTIVE) ERR-PROJECT-NOT-ACTIVE)
      (asserts! (<= result RESULT-CONDITIONAL) ERR-INVALID-PARAMETERS)
      (asserts! (> (len validated-type) u0) ERR-INVALID-PARAMETERS)
      
      (map-set inspections
        { inspection-id: new-id }
        {
          project-id: project-id,
          inspector: tx-sender,
          inspection-type: validated-type,
          result: result,
          notes: validated-notes,
          timestamp: block-height,
          verification-hash: validated-hash
        }
      )
      
      (let ((updated-count (+ (get inspection-count project-data) u1))
            (updated-passed (if (or (is-eq result RESULT-PASSED) (is-eq result RESULT-CONDITIONAL))
                              (+ (get passed-inspection-count project-data) u1)
                              (get passed-inspection-count project-data))))
        (map-set projects
          { project-id: project-id }
          (merge project-data {
            inspection-count: updated-count,
            passed-inspection-count: updated-passed,
            updated-at: block-height
          })
        )
      )
      
      (match (get-inspector tx-sender)
        inspector-data
          (map-set inspectors
            { inspector-address: tx-sender }
            (merge inspector-data {
              total-inspections: (+ (get total-inspections inspector-data) u1)
            })
          )
        false
      )
      
      (var-set inspection-counter new-id)
      (ok new-id)
    )
  )
)

;; Reports compliance violation and automatically adjusts project status based on severity
(define-public (report-violation 
                 (project-id uint) 
                 (category (string-ascii 100)) 
                 (severity uint) 
                 (description (string-ascii 500)))
  (let ((project-data (unwrap! (get-project project-id) ERR-PROJECT-NOT-FOUND))
        (new-id (+ (var-get violation-counter) u1))
        (validated-category (if (and (> (len category) u0) (<= (len category) u100)) category ""))
        (validated-description (if (and (> (len description) u0) (<= (len description) u500)) description "")))
    (begin
      (asserts! (project-exists project-id) ERR-PROJECT-NOT-FOUND)
      (asserts! (is-inspector-valid tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (and (>= severity SEVERITY-MINOR) (<= severity SEVERITY-CRITICAL)) ERR-INVALID-PARAMETERS)
      (asserts! (> (len validated-category) u0) ERR-INVALID-PARAMETERS)
      (asserts! (> (len validated-description) u0) ERR-INVALID-PARAMETERS)
      
      (map-set violations
        { violation-id: new-id }
        {
          project-id: project-id,
          reporter: tx-sender,
          category: validated-category,
          severity: severity,
          description: validated-description,
          status: VIOLATION-OPEN,
          reported-at: block-height,
          resolved-at: none
        }
      )
      
      (if (>= severity SEVERITY-MAJOR)
        (map-set projects
          { project-id: project-id }
          (merge project-data { 
            compliance-status: COMPLIANCE-REJECTED,
            status: STATUS-SUSPENDED,
            updated-at: block-height
          })
        )
        (map-set projects
          { project-id: project-id }
          (merge project-data { 
            compliance-status: COMPLIANCE-NEEDS-CORRECTION,
            updated-at: block-height
          })
        )
      )
      
      (var-set violation-counter new-id)
      (ok new-id)
    )
  )
)

;; Marks violation as resolved by authorized project manager
(define-public (resolve-violation (violation-id uint))
  (let ((violation-data (unwrap! (get-violation violation-id) ERR-VIOLATION-NOT-FOUND)))
    (begin
      (asserts! (violation-exists violation-id) ERR-VIOLATION-NOT-FOUND)
      (asserts! (is-project-manager (get project-id violation-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get status violation-data) VIOLATION-OPEN) ERR-INVALID-STATUS)
      
      (map-set violations
        { violation-id: violation-id }
        (merge violation-data {
          status: VIOLATION-RESOLVED,
          resolved-at: (some block-height)
        })
      )
      
      (ok true)
    )
  )
)

;; Grants management permissions to additional users for project
(define-public (authorize-manager (project-id uint) (manager principal))
  (let ((project-data (unwrap! (get-project project-id) ERR-PROJECT-NOT-FOUND))
        (validated-manager (if (not (is-eq manager tx-sender)) manager tx-sender)))
    (begin
      (asserts! (project-exists project-id) ERR-PROJECT-NOT-FOUND)
      (asserts! (is-eq (get owner project-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (not (is-eq validated-manager tx-sender)) ERR-INVALID-PARAMETERS)
      
      (map-set project-authorizations
        { project-id: project-id, manager: validated-manager }
        { authorized: true }
      )
      
      (ok true)
    )
  )
)

;; Revokes management permissions from previously authorized user
(define-public (revoke-authorization (project-id uint) (manager principal))
  (let ((project-data (unwrap! (get-project project-id) ERR-PROJECT-NOT-FOUND))
        (auth-key { project-id: project-id, manager: manager }))
    (begin
      (asserts! (project-exists project-id) ERR-PROJECT-NOT-FOUND)
      (asserts! (is-eq (get owner project-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-some (map-get? project-authorizations auth-key)) ERR-UNAUTHORIZED-ACCESS)
      
      (map-delete project-authorizations auth-key)
      
      (ok true)
    )
  )
)

;; Deactivates inspector and returns staked tokens (admin only)
(define-public (deactivate-inspector (inspector-address principal))
  (let ((inspector-data (unwrap! (get-inspector inspector-address) ERR-INSPECTOR-NOT-FOUND))
        (validated-address inspector-address))
    (begin
      (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (inspector-exists validated-address) ERR-INSPECTOR-NOT-FOUND)
      
      (map-set inspectors
        { inspector-address: validated-address }
        (merge inspector-data { is-active: false })
      )
      
      (let ((stake-data (unwrap! (map-get? inspector-stakes { inspector-address: validated-address }) ERR-INSPECTOR-NOT-FOUND)))
        (try! (as-contract (stx-transfer? (get staked-tokens stake-data) tx-sender validated-address)))
        (map-delete inspector-stakes { inspector-address: validated-address })
      )
      
      (ok true)
    )
  )
)

;; Updates minimum stake requirement for new inspectors (admin only)
(define-public (set-stake-requirement (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> new-amount u0) ERR-INVALID-PARAMETERS)
    
    (var-set inspector-stake-requirement new-amount)
    (ok true)
  )
)