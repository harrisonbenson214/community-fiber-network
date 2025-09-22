;; Network Governance Contract
;; Democratic governance structure for community fiber network decisions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1000))
(define-constant ERR_NOT_FOUND (err u1001))
(define-constant ERR_INVALID_PROPOSAL (err u1002))
(define-constant ERR_VOTING_CLOSED (err u1003))
(define-constant VOTING_PERIOD u1000) ;; blocks

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var member-counter uint u0)
(define-data-var total-voting-power uint u0)

;; Data Maps
(define-map governance-members
  principal
  {
    voting-power: uint,
    membership-date: uint,
    active: bool,
    contribution-score: uint
  }
)

(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: (string-ascii 30),
    budget-amount: uint,
    voting-start: uint,
    voting-end: uint,
    votes-for: uint,
    votes-against: uint,
    status: (string-ascii 20)
  }
)

(define-map member-votes
  {member: principal, proposal-id: uint}
  {
    vote: bool,
    voting-power-used: uint,
    vote-date: uint
  }
)

;; Public Functions
(define-public (register-member (voting-power uint))
  (begin
    (asserts! (is-none (map-get? governance-members tx-sender)) ERR_UNAUTHORIZED)
    
    (map-set governance-members tx-sender
      {
        voting-power: voting-power,
        membership-date: block-height,
        active: true,
        contribution-score: u0
      }
    )
    
    (var-set member-counter (+ (var-get member-counter) u1))
    (var-set total-voting-power (+ (var-get total-voting-power) voting-power))
    
    (ok true)
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (type (string-ascii 30)) (budget uint))
  (let
    (
      (proposal-id (+ (var-get proposal-counter) u1))
      (member (unwrap! (map-get? governance-members tx-sender) ERR_UNAUTHORIZED))
    )
    (asserts! (get active member) ERR_UNAUTHORIZED)
    
    (map-set proposals proposal-id
      {
        proposer: tx-sender,
        title: title,
        description: description,
        proposal-type: type,
        budget-amount: budget,
        voting-start: block-height,
        voting-end: (+ block-height VOTING_PERIOD),
        votes-for: u0,
        votes-against: u0,
        status: "active"
      }
    )
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_NOT_FOUND))
      (member (unwrap! (map-get? governance-members tx-sender) ERR_UNAUTHORIZED))
      (voting-power (get voting-power member))
    )
    (asserts! (get active member) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status proposal) "active") ERR_VOTING_CLOSED)
    (asserts! (< block-height (get voting-end proposal)) ERR_VOTING_CLOSED)
    (asserts! (is-none (map-get? member-votes {member: tx-sender, proposal-id: proposal-id})) ERR_UNAUTHORIZED)
    
    ;; Record vote
    (map-set member-votes {member: tx-sender, proposal-id: proposal-id}
      {
        vote: support,
        voting-power-used: voting-power,
        vote-date: block-height
      }
    )
    
    ;; Update proposal vote counts
    (if support
      (map-set proposals proposal-id
        (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
      )
      (map-set proposals proposal-id
        (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
      )
    )
    
    (ok true)
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_NOT_FOUND))
      (votes-for (get votes-for proposal))
      (votes-against (get votes-against proposal))
      (total-votes (+ votes-for votes-against))
      (quorum-met (> total-votes (/ (var-get total-voting-power) u2)))
      (passed (and quorum-met (> votes-for votes-against)))
    )
    (asserts! (>= block-height (get voting-end proposal)) ERR_VOTING_CLOSED)
    (asserts! (is-eq (get status proposal) "active") ERR_VOTING_CLOSED)
    
    (map-set proposals proposal-id
      (merge proposal { status: (if passed "passed" "rejected") })
    )
    
    (ok passed)
  )
)

;; Read-only Functions
(define-read-only (get-member-info (member principal))
  (map-get? governance-members member)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (member principal) (proposal-id uint))
  (map-get? member-votes {member: member, proposal-id: proposal-id})
)

(define-read-only (get-governance-stats)
  {
    total-members: (var-get member-counter),
    total-proposals: (var-get proposal-counter),
    total-voting-power: (var-get total-voting-power)
  }
)
