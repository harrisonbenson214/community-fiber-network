;; Access Equity Contract
;; Ensure equitable access and affordable pricing for all community members

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1200))
(define-constant ERR_NOT_FOUND (err u1201))
(define-constant ERR_INVALID_INCOME (err u1202))

;; Data Variables
(define-data-var subscriber-counter uint u0)
(define-data-var subsidy-pool uint u1000000) ;; Total subsidy funds available
(define-data-var base-price uint u50) ;; Base monthly price

;; Data Maps
(define-map subscribers
  principal
  {
    income-level: uint,
    household-size: uint,
    service-tier: (string-ascii 20),
    monthly-rate: uint,
    subsidy-amount: uint,
    enrollment-date: uint,
    active: bool
  }
)

(define-map income-tiers
  uint
  {
    tier-name: (string-ascii 30),
    max-income: uint,
    discount-percentage: uint
  }
)

(define-map digital-inclusion-programs
  (string-ascii 50)
  {
    program-description: (string-ascii 300),
    target-demographic: (string-ascii 100),
    benefit-amount: uint,
    active: bool
  }
)

;; Public Functions
(define-public (register-subscriber (income uint) (household-size uint) (service-tier (string-ascii 20)))
  (let
    (
      (monthly-rate (calculate-subsidized-rate income))
      (subsidy-amount (- (var-get base-price) monthly-rate))
    )
    (asserts! (> income u0) ERR_INVALID_INCOME)
    (asserts! (is-none (map-get? subscribers tx-sender)) ERR_UNAUTHORIZED)
    
    (map-set subscribers tx-sender
      {
        income-level: income,
        household-size: household-size,
        service-tier: service-tier,
        monthly-rate: monthly-rate,
        subsidy-amount: subsidy-amount,
        enrollment-date: block-height,
        active: true
      }
    )
    
    (var-set subscriber-counter (+ (var-get subscriber-counter) u1))
    (ok monthly-rate)
  )
)

(define-public (set-income-tier (tier-id uint) (tier-name (string-ascii 30)) (max-income uint) (discount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set income-tiers tier-id
      {
        tier-name: tier-name,
        max-income: max-income,
        discount-percentage: discount
      }
    )
    
    (ok true)
  )
)

(define-public (create-inclusion-program (program-name (string-ascii 50)) (description (string-ascii 300)) (target (string-ascii 100)) (benefit uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set digital-inclusion-programs program-name
      {
        program-description: description,
        target-demographic: target,
        benefit-amount: benefit,
        active: true
      }
    )
    
    (ok true)
  )
)

;; Private Functions
(define-private (calculate-subsidized-rate (income uint))
  (let
    (
      (base-rate (var-get base-price))
    )
    (if (<= income u30000)
      (/ base-rate u4) ;; 75% discount for very low income
      (if (<= income u50000)
        (/ base-rate u2) ;; 50% discount for low income
        (if (<= income u75000)
          (/ (* base-rate u3) u4) ;; 25% discount for moderate income
          base-rate ;; Full price for higher income
        )
      )
    )
  )
)

;; Read-only Functions
(define-read-only (get-subscriber-info (subscriber principal))
  (map-get? subscribers subscriber)
)

(define-read-only (get-income-tier (tier-id uint))
  (map-get? income-tiers tier-id)
)

(define-read-only (get-inclusion-program (program-name (string-ascii 50)))
  (map-get? digital-inclusion-programs program-name)
)

(define-read-only (calculate-rate-for-income (income uint))
  (calculate-subsidized-rate income)
)

(define-read-only (get-equity-stats)
  {
    total-subscribers: (var-get subscriber-counter),
    available-subsidy-funds: (var-get subsidy-pool),
    base-monthly-rate: (var-get base-price)
  }
)
