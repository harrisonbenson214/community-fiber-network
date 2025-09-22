;; Infrastructure Management Contract
;; Manage fiber network infrastructure and maintenance coordination

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1100))
(define-constant ERR_NOT_FOUND (err u1101))

;; Data Variables
(define-data-var asset-counter uint u0)
(define-data-var maintenance-counter uint u0)
(define-data-var network-health uint u100)

;; Data Maps
(define-map network-assets
  uint
  {
    asset-type: (string-ascii 50),
    location: (string-ascii 200),
    installation-date: uint,
    last-maintenance: uint,
    status: (string-ascii 20),
    performance-score: uint
  }
)

(define-map maintenance-records
  uint
  {
    asset-id: uint,
    maintenance-type: (string-ascii 50),
    technician: principal,
    scheduled-date: uint,
    completion-date: (optional uint),
    status: (string-ascii 20),
    cost: uint
  }
)

;; Public Functions
(define-public (register-asset (asset-type (string-ascii 50)) (location (string-ascii 200)))
  (let
    (
      (asset-id (+ (var-get asset-counter) u1))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set network-assets asset-id
      {
        asset-type: asset-type,
        location: location,
        installation-date: block-height,
        last-maintenance: block-height,
        status: "active",
        performance-score: u100
      }
    )
    
    (var-set asset-counter asset-id)
    (ok asset-id)
  )
)

(define-public (schedule-maintenance (asset-id uint) (maintenance-type (string-ascii 50)) (scheduled-date uint) (cost uint))
  (let
    (
      (maintenance-id (+ (var-get maintenance-counter) u1))
    )
    (asserts! (is-some (map-get? network-assets asset-id)) ERR_NOT_FOUND)
    
    (map-set maintenance-records maintenance-id
      {
        asset-id: asset-id,
        maintenance-type: maintenance-type,
        technician: tx-sender,
        scheduled-date: scheduled-date,
        completion-date: none,
        status: "scheduled",
        cost: cost
      }
    )
    
    (var-set maintenance-counter maintenance-id)
    (ok maintenance-id)
  )
)

(define-public (complete-maintenance (maintenance-id uint))
  (let
    (
      (maintenance (unwrap! (map-get? maintenance-records maintenance-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get technician maintenance)) ERR_UNAUTHORIZED)
    
    (map-set maintenance-records maintenance-id
      (merge maintenance 
        {
          completion-date: (some block-height),
          status: "completed"
        }
      )
    )
    
    ;; Update asset maintenance date
    (let
      (
        (asset (unwrap! (map-get? network-assets (get asset-id maintenance)) ERR_NOT_FOUND))
      )
      (map-set network-assets (get asset-id maintenance)
        (merge asset { last-maintenance: block-height })
      )
    )
    
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-asset (asset-id uint))
  (map-get? network-assets asset-id)
)

(define-read-only (get-maintenance-record (maintenance-id uint))
  (map-get? maintenance-records maintenance-id)
)

(define-read-only (get-infrastructure-stats)
  {
    total-assets: (var-get asset-counter),
    total-maintenance: (var-get maintenance-counter),
    network-health: (var-get network-health)
  }
)
