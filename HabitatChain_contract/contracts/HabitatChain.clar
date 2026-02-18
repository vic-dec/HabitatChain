;; title: HabitatChain
;; version: 1.0.0
;; summary: Protected Area Designation Governance
;; description: Governance contract for protected area designation with stakeholder
;;              participation and expert oracle validation for habitat decisions.

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-ALREADY-REGISTERED   (err u101))
(define-constant ERR-NOT-REGISTERED       (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND   (err u103))
(define-constant ERR-PROPOSAL-EXPIRED     (err u104))
(define-constant ERR-PROPOSAL-ACTIVE      (err u105))
(define-constant ERR-ALREADY-VOTED        (err u106))
(define-constant ERR-INVALID-VOTE         (err u107))
(define-constant ERR-ORACLE-NOT-FOUND     (err u108))
(define-constant ERR-ORACLE-ALREADY-SET   (err u109))
(define-constant ERR-NOT-VALIDATED        (err u110))
(define-constant ERR-ALREADY-FINALIZED    (err u111))
(define-constant ERR-QUORUM-NOT-MET       (err u112))
(define-constant ERR-INVALID-PARAM        (err u113))
(define-constant ERR-ORACLE-REJECTED      (err u114))

;; Proposal statuses
(define-constant STATUS-PENDING    u0)
(define-constant STATUS-ACTIVE     u1)
(define-constant STATUS-VALIDATED  u2)
(define-constant STATUS-PASSED     u3)
(define-constant STATUS-REJECTED   u4)
(define-constant STATUS-EXPIRED    u5)

;; Stakeholder roles
(define-constant ROLE-COMMUNITY    u1)
(define-constant ROLE-NGO          u2)
(define-constant ROLE-GOVERNMENT   u3)

;; Governance parameters
(define-constant VOTING-PERIOD     u1440)  ;; ~10 days in blocks
(define-constant QUORUM-THRESHOLD  u30)    ;; 30% of registered stakeholders
(define-constant PASS-THRESHOLD    u51)    ;; Simple majority (51%)

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var proposal-count       uint u0)
(define-data-var oracle-count         uint u0)
(define-data-var stakeholder-count    uint u0)
(define-data-var total-area-protected uint u0) ;; in hectares

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Registered expert oracles
(define-map oracles
  { oracle-id: uint }
  {
    address:     principal,
    name:        (string-ascii 64),
    specialty:   (string-ascii 64),   ;; e.g. "marine", "forest", "wetland"
    active:      bool,
    validations: uint
  }
)

;; Index oracle address -> oracle-id
(define-map oracle-by-address
  { address: principal }
  { oracle-id: uint }
)

;; Registered stakeholders
(define-map stakeholders
  { address: principal }
  {
    role:         uint,
    weight:       uint,      ;; voting weight (1-3 based on role)
    registered-at: uint,
    proposals-voted: uint
  }
)

;; Protected area designation proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer:         principal,
    title:            (string-ascii 128),
    location:         (string-ascii 128),
    area-hectares:    uint,
    description:      (string-ascii 256),
    status:           uint,
    created-at:       uint,
    voting-ends-at:   uint,
    votes-for:        uint,
    votes-against:    uint,
    total-weight-for: uint,
    total-weight-against: uint,
    oracle-id:        (optional uint),
    oracle-approved:  (optional bool),
    oracle-notes:     (optional (string-ascii 256)),
    finalized-at:     (optional uint)
  }
)

;; Track which stakeholders have voted on which proposals
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote:   bool,   ;; true = for, false = against
    weight: uint,
    block:  uint
  }
)

;; Track proposals assigned to each oracle for validation
(define-map oracle-assignments
  { oracle-id: uint, proposal-id: uint }
  { assigned-at: uint }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-oracle (address principal))
  (is-some (map-get? oracle-by-address { address: address }))
)

(define-private (is-stakeholder (address principal))
  (is-some (map-get? stakeholders { address: address }))
)

(define-private (role-to-weight (role uint))
  (if (is-eq role ROLE-GOVERNMENT)
    u3
    (if (is-eq role ROLE-NGO)
      u2
      u1)  ;; ROLE-COMMUNITY
  )
)

(define-private (proposal-is-active (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    p (and
        (is-eq (get status p) STATUS-ACTIVE)
        (<= stacks-block-height (get voting-ends-at p)))
    false
  )
)

;; ============================================================
;; ORACLE MANAGEMENT (owner only)
;; ============================================================

;; Register a new expert oracle
(define-public (register-oracle
    (address principal)
    (name (string-ascii 64))
    (specialty (string-ascii 64)))
  (let (
    (new-id (+ (var-get oracle-count) u1))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-oracle address)) ERR-ALREADY-REGISTERED)
    (asserts! (> (len name) u0) ERR-INVALID-PARAM)
    (asserts! (> (len specialty) u0) ERR-INVALID-PARAM)
    (map-set oracles
      { oracle-id: new-id }
      {
        address:     address,
        name:        name,
        specialty:   specialty,
        active:      true,
        validations: u0
      }
    )
    (map-set oracle-by-address
      { address: address }
      { oracle-id: new-id }
    )
    (var-set oracle-count new-id)
    (ok new-id)
  )
)

;; Deactivate an oracle
(define-public (deactivate-oracle (oracle-id uint))
  (let (
    (oracle (unwrap! (map-get? oracles { oracle-id: oracle-id }) ERR-ORACLE-NOT-FOUND))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set oracles
      { oracle-id: oracle-id }
      (merge oracle { active: false })
    )
    (ok true)
  )
)

;; ============================================================
;; STAKEHOLDER MANAGEMENT
;; ============================================================

;; Register as a stakeholder (self-registration)
(define-public (register-stakeholder (role uint))
  (begin
    (asserts! (not (is-stakeholder tx-sender)) ERR-ALREADY-REGISTERED)
    (asserts!
      (or (is-eq role ROLE-COMMUNITY)
          (or (is-eq role ROLE-NGO) (is-eq role ROLE-GOVERNMENT)))
      ERR-INVALID-PARAM)
    (map-set stakeholders
      { address: tx-sender }
      {
        role:            role,
        weight:          (role-to-weight role),
        registered-at:   stacks-block-height,
        proposals-voted: u0
      }
    )
    (var-set stakeholder-count (+ (var-get stakeholder-count) u1))
    (ok true)
  )
)

;; ============================================================
;; PROPOSAL LIFECYCLE
;; ============================================================

;; Submit a new protected area designation proposal
(define-public (submit-proposal
    (title (string-ascii 128))
    (location (string-ascii 128))
    (area-hectares uint)
    (description (string-ascii 256)))
  (let (
    (new-id (+ (var-get proposal-count) u1))
  )
    (asserts! (is-stakeholder tx-sender) ERR-NOT-REGISTERED)
    (asserts! (> (len title) u0) ERR-INVALID-PARAM)
    (asserts! (> (len location) u0) ERR-INVALID-PARAM)
    (asserts! (> area-hectares u0) ERR-INVALID-PARAM)
    (map-set proposals
      { proposal-id: new-id }
      {
        proposer:             tx-sender,
        title:                title,
        location:             location,
        area-hectares:        area-hectares,
        description:          description,
        status:               STATUS-PENDING,
        created-at:          stacks-block-height,
        voting-ends-at:       (+ stacks-block-height VOTING-PERIOD),
        votes-for:            u0,
        votes-against:        u0,
        total-weight-for:     u0,
        total-weight-against: u0,
        oracle-id:            none,
        oracle-approved:      none,
        oracle-notes:         none,
        finalized-at:         none
      }
    )
    (var-set proposal-count new-id)
    (ok new-id)
  )
)

;; Owner activates a proposal and assigns it to an oracle for validation
(define-public (activate-proposal (proposal-id uint) (oracle-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (oracle   (unwrap! (map-get? oracles   { oracle-id: oracle-id })     ERR-ORACLE-NOT-FOUND))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status proposal) STATUS-PENDING) ERR-PROPOSAL-ACTIVE)
    (asserts! (get active oracle) ERR-NOT-AUTHORIZED)
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal
        {
          status:    STATUS-ACTIVE,
          oracle-id: (some oracle-id)
        }
      )
    )
    (map-set oracle-assignments
      { oracle-id: oracle-id, proposal-id: proposal-id }
      { assigned-at: stacks-block-height }
    )
    (ok true)
  )
)

;; ============================================================
;; ORACLE VALIDATION
;; ============================================================

;; Expert oracle submits their validation decision
(define-public (submit-oracle-validation
    (proposal-id uint)
    (approved bool)
    (notes (string-ascii 256)))
  (let (
    (oracle-entry (unwrap! (map-get? oracle-by-address { address: tx-sender }) ERR-NOT-AUTHORIZED))
    (oracle-id    (get oracle-id oracle-entry))
    (oracle       (unwrap! (map-get? oracles { oracle-id: oracle-id }) ERR-ORACLE-NOT-FOUND))
    (proposal     (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
  )
    ;; Caller must be the assigned oracle for this proposal
    (asserts! (is-some (map-get? oracle-assignments { oracle-id: oracle-id, proposal-id: proposal-id }))
              ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-FOUND)
    (asserts! (is-none (get oracle-approved proposal)) ERR-ORACLE-ALREADY-SET)

    (let (
      (new-status (if approved STATUS-VALIDATED STATUS-REJECTED))
    )
      ;; Update proposal with oracle decision
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal
          {
            oracle-approved: (some approved),
            oracle-notes:    (some notes),
            status:          new-status
          }
        )
      )
      ;; Increment oracle validation count
      (map-set oracles
        { oracle-id: oracle-id }
        (merge oracle { validations: (+ (get validations oracle) u1) })
      )
      (ok approved)
    )
  )
)

;; ============================================================
;; STAKEHOLDER VOTING
;; ============================================================

;; Cast a vote on a validated proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
  (let (
    (stakeholder (unwrap! (map-get? stakeholders { address: tx-sender }) ERR-NOT-REGISTERED))
    (proposal    (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
  )
    (asserts! (proposal-is-active proposal-id) ERR-PROPOSAL-EXPIRED)
    ;; Proposal must have oracle approval before stakeholders can vote
    (asserts! (is-eq (get status proposal) STATUS-VALIDATED) ERR-NOT-VALIDATED)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
              ERR-ALREADY-VOTED)

    (let (
      (weight (get weight stakeholder))
      (new-for     (if vote-for
                     (+ (get total-weight-for proposal) weight)
                     (get total-weight-for proposal)))
      (new-against (if vote-for
                     (get total-weight-against proposal)
                     (+ (get total-weight-against proposal) weight)))
      (new-votes-for     (if vote-for (+ (get votes-for proposal) u1)
                             (get votes-for proposal)))
      (new-votes-against (if vote-for (get votes-against proposal)
                             (+ (get votes-against proposal) u1)))
    )
      ;; Record the vote
      (map-set votes
        { proposal-id: proposal-id, voter: tx-sender }
        { vote: vote-for, weight: weight, block: stacks-block-height }
      )
      ;; Update vote tallies
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal
          {
            votes-for:            new-votes-for,
            votes-against:        new-votes-against,
            total-weight-for:     new-for,
            total-weight-against: new-against
          }
        )
      )
      ;; Update stakeholder's vote count
      (map-set stakeholders
        { address: tx-sender }
        (merge stakeholder { proposals-voted: (+ (get proposals-voted stakeholder) u1) })
      )
      (ok weight)
    )
  )
)

;; ============================================================
;; FINALIZATION
;; ============================================================

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (total-stakeholders (var-get stakeholder-count))
  )
    ;; Must be past voting window and in VALIDATED status
    (asserts! (is-eq (get status proposal) STATUS-VALIDATED) ERR-PROPOSAL-NOT-FOUND)
    (asserts! (> stacks-block-height (get voting-ends-at proposal)) ERR-PROPOSAL-ACTIVE)
    (asserts! (is-none (get finalized-at proposal)) ERR-ALREADY-FINALIZED)

    (let (
      (total-votes  (+ (get votes-for proposal) (get votes-against proposal)))
      ;; Check quorum: total voters >= QUORUM-THRESHOLD% of registered stakeholders
      (quorum-met   (>= (* total-votes u100)
                        (* total-stakeholders QUORUM-THRESHOLD)))
      (weight-for   (get total-weight-for proposal))
      (weight-against (get total-weight-against proposal))
      (total-weight (+ weight-for weight-against))
      ;; Weighted majority check
      (passes       (and quorum-met
                        (> total-weight u0)
                        (>= (* weight-for u100)
                            (* total-weight PASS-THRESHOLD))))
      (final-status (if passes STATUS-PASSED STATUS-REJECTED))
    )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal
          {
            status:       final-status,
            finalized-at: (some stacks-block-height)
          }
        )
      )
      ;; If passed, add area to total protected
      (if passes
        (var-set total-area-protected
          (+ (var-get total-area-protected) (get area-hectares proposal)))
        false
      )
      (ok final-status)
    )
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get stakeholder details
(define-read-only (get-stakeholder (address principal))
  (map-get? stakeholders { address: address })
)

;; Get oracle details
(define-read-only (get-oracle (oracle-id uint))
  (map-get? oracles { oracle-id: oracle-id })
)

;; Get oracle by address
(define-read-only (get-oracle-by-address (address principal))
  (match (map-get? oracle-by-address { address: address })
    entry (map-get? oracles { oracle-id: (get oracle-id entry) })
    none
  )
)

;; Get vote details for a specific voter on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get governance statistics
(define-read-only (get-governance-stats)
  {
    total-proposals:      (var-get proposal-count),
    total-oracles:        (var-get oracle-count),
    total-stakeholders:   (var-get stakeholder-count),
    total-area-protected: (var-get total-area-protected)
  }
)

;; Check if a principal is a registered stakeholder
(define-read-only (is-registered-stakeholder (address principal))
  (is-stakeholder address)
)

;; Check if a principal is a registered oracle
(define-read-only (is-registered-oracle (address principal))
  (is-oracle address)
)

;; Get current voting parameters
(define-read-only (get-voting-parameters)
  {
    voting-period:    VOTING-PERIOD,
    quorum-threshold: QUORUM-THRESHOLD,
    pass-threshold:   PASS-THRESHOLD
  }
)

;; Check proposal voting status
(define-read-only (get-proposal-voting-status (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
      (let (
        (total-votes  (+ (get votes-for proposal) (get votes-against proposal)))
        (weight-total (+ (get total-weight-for proposal) (get total-weight-against proposal)))
      )
        (some {
          votes-for:            (get votes-for proposal),
          votes-against:        (get votes-against proposal),
          total-weight-for:     (get total-weight-for proposal),
          total-weight-against: (get total-weight-against proposal),
          blocks-remaining:     (if (> (get voting-ends-at proposal) stacks-block-height)
                                    (- (get voting-ends-at proposal) stacks-block-height)
                                    u0),
          oracle-approved:      (get oracle-approved proposal),
          status:               (get status proposal)
        })
      )
    none
  )
)
